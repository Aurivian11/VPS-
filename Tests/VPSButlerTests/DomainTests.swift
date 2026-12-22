import CryptoKit
import XCTest
@testable import VPSButlerCore

final class DomainTests: XCTestCase {
    func testParseDateKeepsCalendarDay() {
        XCTAssertEqual(Domain.isoDay(Domain.parseDate("2026-02-28")!), "2026-02-28")
        XCTAssertEqual(Domain.isoDay(Domain.parseDate("2026/2/8")!), "2026-02-08")
        XCTAssertNil(Domain.parseDate("2026-02-30"))
        XCTAssertNil(Domain.parseDate("not-a-date"))
    }

    func testAddMonthsClampsEndOfMonth() {
        XCTAssertEqual(Domain.addMonths("2026-01-31", months: 1), "2026-02-28")
        XCTAssertEqual(Domain.addMonths("2024-01-31", months: 1), "2024-02-29")
        XCTAssertEqual(Domain.addMonths("2026-11-30", months: 3), "2027-02-28")
    }

    func testMonthlyCostConversion() {
        let server = ServerRecord(
            name: "n1",
            monthlyCostAmount: "12",
            monthlyCostCurrency: .USD,
            monthlyCostCycle: .yearly
        )
        let monthly = Domain.monthlyCNY(server, rates: Domain.defaultRates)!
        XCTAssertEqual(monthly, 12 * 6.7796 / 12, accuracy: 0.0001)

        var excluded = server
        excluded.excludeFromCosts = true
        let summary = Domain.calculateCosts([server, excluded], rates: Domain.defaultRates)
        XCTAssertEqual(summary.includedCount, 1)
        XCTAssertEqual(summary.monthlyTotal, monthly, accuracy: 0.0001)
        XCTAssertEqual(summary.yearlyTotal, 12 * 6.7796, accuracy: 0.0001)
    }

    func testRenewalAdvancesExpiry() throws {
        let server = ServerRecord(
            name: "n1",
            monthlyCostAmount: "10",
            monthlyCostCurrency: .CNY,
            monthlyCostCycle: .monthly,
            renewalDate: "2026-01-31"
        )
        let result = try Domain.recordRenewal(
            server: server,
            amount: "10",
            currency: .CNY,
            cycle: .monthly,
            periods: 1,
            paidOn: "2026-01-20",
            newExpiry: nil,
            baseDate: nil,
            note: "测试",
            now: Date(timeIntervalSince1970: 1_768_000_000)
        )
        XCTAssertEqual(result.record.newExpiry, "2026-02-28")
        XCTAssertEqual(result.server.renewalDate, "2026-02-28")
        XCTAssertEqual(result.server.renewalHistory.count, 1)
    }

    func testRenewalRejectsNonAdvancingDate() {
        let server = ServerRecord(name: "n1", renewalDate: "2026-03-01")
        XCTAssertThrowsError(
            try Domain.recordRenewal(
                server: server,
                amount: "8",
                currency: .USD,
                cycle: .monthly,
                periods: 1,
                paidOn: "2026-02-01",
                newExpiry: "2026-03-01",
                baseDate: nil,
                note: ""
            )
        )
    }

    func testSearchAndSort() {
        let pinned = ServerRecord(name: "Beta", ipAddress: "10.0.0.2", tags: ["edge"], renewalDate: "2026-12-30", isPinned: true)
        let due = ServerRecord(name: "Alpha", provider: "Northwind", renewalDate: "2026-12-01")
        XCTAssertTrue(Domain.matchesQuery(pinned, query: "edge"))
        XCTAssertTrue(Domain.matchesQuery(due, query: "north"))
        XCTAssertFalse(Domain.matchesQuery(due, query: "tokyo"))
        let sorted = Domain.sortServers([due, pinned], mode: .smart, rates: Domain.defaultRates)
        XCTAssertEqual(sorted.first?.name, "Beta")
        let byDue = Domain.sortServers([pinned, due], mode: .due, rates: Domain.defaultRates, today: Domain.parseDate("2026-11-01")!)
        XCTAssertEqual(byDue.first?.name, "Alpha")
    }

    func testSSHCommandQuoting() throws {
        let server = ServerRecord(name: "n1", ipAddress: "192.0.2.10", sshPort: "2222", username: "admin")
        XCTAssertEqual(try Domain.sshCommand(server), "ssh -p 2222 -- 'admin@192.0.2.10'")
    }

    func testReminderSlots() {
        XCTAssertEqual(Domain.reminderSlot(daysLeft: 7), "day7")
        XCTAssertEqual(Domain.reminderSlot(daysLeft: 2), "day7")
        XCTAssertEqual(Domain.reminderSlot(daysLeft: 1), "day1")
        XCTAssertEqual(Domain.reminderSlot(daysLeft: 0), "day0")
        XCTAssertNil(Domain.reminderSlot(daysLeft: 8))
        XCTAssertNil(Domain.reminderSlot(daysLeft: -1))
    }

    func testVaultRoundTrip() throws {
        let key = SymmetricKey(size: .bits256)
        let vault = Domain.sampleVault(now: Domain.parseDate("2026-12-21")!)
        let sealed = try VaultCrypto.seal(vault, key: key)
        let opened = try VaultCrypto.open(sealed, key: key)
        XCTAssertEqual(opened.servers.count, 3)
        XCTAssertEqual(opened.commands.count, 2)
        XCTAssertEqual(opened.servers.first?.sshPassword, "demo-ssh-tokyo")
    }

    func testTelegramCommandsAndPrivacy() {
        XCTAssertEqual(TelegramFormat.parseCommand("检查"), .check)
        XCTAssertEqual(TelegramFormat.parseCommand("/due 15"), .due(15))
        XCTAssertEqual(TelegramFormat.parseCommand("到期 7"), .due(7))
        XCTAssertEqual(TelegramFormat.parseCommand("开销"), .cost)
        XCTAssertEqual(TelegramFormat.parseCommand("/help"), .help)
        let text = TelegramFormat.checkText(servers: Domain.sampleVault().servers)
        XCTAssertFalse(text.contains("203.0.113.10"))
        XCTAssertFalse(text.contains("demo-ssh-tokyo"))
        XCTAssertTrue(TelegramFormat.helpText().contains("不含 IP"))
    }

    func testWidgetSnapshotHidesSecretsAndLock() throws {
        let vault = Domain.sampleVault()
        let snapshot = WidgetSnapshot.make(from: vault)
        let encoded = String(data: try JSONEncoder().encode(snapshot), encoding: .utf8) ?? ""
        XCTAssertFalse(snapshot.locked)
        XCTAssertFalse(encoded.contains("203.0.113"))
        XCTAssertFalse(encoded.contains("demo-ssh"))
        XCTAssertFalse(snapshot.dueSoon.isEmpty)

        var locked = vault
        locked.settings.lockEnabled = true
        let hidden = WidgetSnapshot.make(from: locked)
        XCTAssertTrue(hidden.locked)
        XCTAssertTrue(hidden.dueSoon.isEmpty)
        XCTAssertEqual(hidden.serverCount, 0)
        XCTAssertEqual(hidden.monthlyCNY, 0)
    }
}
