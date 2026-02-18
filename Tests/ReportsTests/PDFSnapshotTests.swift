import XCTest
@testable import Reports
@testable import StreamKit
@testable import Domain
import PDFKit
#if canImport(UIKit)
// UIKit-only PDF renderer exercised below.
#endif

final class PDFSnapshotTests: XCTestCase {
    func testPDFContainsCoverAndMetricsText() throws {
#if !canImport(UIKit)
        throw XCTSkip("PDF generation is only supported on UIKit platforms")
#else
        let samples = [
            TimedSample(timestampMs: 0, value: 0.0),
            TimedSample(timestampMs: 10, value: 0.5),
            TimedSample(timestampMs: 20, value: 1.0)
        ]
        let result = TestResult(t0Ms: 0, tPeakMs: 20, peak: 1.0, timeToPeakMs: 20, impulse: 10.0, rfd: 5.0, fatigueIndex: 0.8)
        let device = Device(name: "FET-Dev")
        let ctx = ReportContext(patient: "Unit Tester", sessionDate: Date(timeIntervalSince1970: 1_700_000_000), device: device, calibration: nil, result: result, samples: samples)
        let branding = ReportBranding(clinicName: "Clinic A")

        let gen = PDFReportGenerator()
        let data = try gen.generatePDF(context: ctx, branding: branding, chartImage: nil)
        guard let pdf = PDFDocument(data: data) else {
            XCTFail("Failed to load generated PDF"); return
        }
        var allText = ""
        for i in 0..<pdf.pageCount {
            if let page = pdf.page(at: i), let t = page.string {
                allText += t + "\n"
            }
        }
        XCTAssertTrue(allText.contains("Force Evaluation Report"))
        XCTAssertTrue(allText.contains("Clinic: Clinic A"))
        XCTAssertTrue(allText.contains("Patient: Unit Tester"))
        XCTAssertTrue(allText.contains("Metrics"))
        XCTAssertTrue(allText.contains("Peak"))
#endif
    }
}
