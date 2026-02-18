import Foundation
import StreamKit
import Domain

#if canImport(UIKit)
import UIKit
public typealias ReportImage = UIImage
#elseif canImport(AppKit)
import AppKit
public typealias ReportImage = NSImage
#else
public typealias ReportImage = AnyObject
#endif

public struct ReportBranding: Sendable, Equatable {
    public var clinicName: String
    public var logo: ReportImage?
    public init(clinicName: String, logo: ReportImage? = nil) {
        self.clinicName = clinicName
        self.logo = logo
    }
    public static func == (lhs: ReportBranding, rhs: ReportBranding) -> Bool {
        lhs.clinicName == rhs.clinicName
    }
}

public struct ReportContext: Sendable, Equatable {
    public var patient: String
    public var sessionDate: Date
    public var device: Device
    public var calibration: Calibration?
    public var result: TestResult
    public var samples: [TimedSample]
    public init(patient: String, sessionDate: Date, device: Device, calibration: Calibration?, result: TestResult, samples: [TimedSample]) {
        self.patient = patient
        self.sessionDate = sessionDate
        self.device = device
        self.calibration = calibration
        self.result = result
        self.samples = samples
    }
}

public enum ReportError: Error { case renderFailed, platformUnsupported }

#if canImport(UIKit)
public final class PDFReportGenerator {
    public init() {}

    public func generatePDF(context: ReportContext, branding: ReportBranding, chartImage: ReportImage?) throws -> Data {
        let pdfMeta: [String: Any] = [
            kCGPDFContextCreator as String: "FETApp",
            kCGPDFContextAuthor as String: branding.clinicName
        ]
        let data = NSMutableData()
        UIGraphicsBeginPDFContextToData(data, .zero, pdfMeta)
        defer { UIGraphicsEndPDFContext() }

        UIGraphicsBeginPDFPage()
        let pageRect = UIGraphicsGetPDFContextBounds()
        drawCover(context: context, branding: branding, in: pageRect)

        UIGraphicsBeginPDFPage()
        drawMetrics(context: context, in: pageRect)
        if let img = chartImage { drawChart(image: img, in: pageRect) }

        UIGraphicsBeginPDFPage()
        drawDevice(context: context, in: pageRect)

        guard let out = data as Data? else { throw ReportError.renderFailed }
        return out
    }

    private func drawCover(context: ReportContext, branding: ReportBranding, in rect: CGRect) {
        let title = "Force Evaluation Report"
        let attrsTitle: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 28)]
        let attrsSub: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 16)]
        title.draw(at: CGPoint(x: 72, y: 72), withAttributes: attrsTitle)
        ("Clinic: \(branding.clinicName)").draw(at: CGPoint(x: 72, y: 120), withAttributes: attrsSub)
        let df = DateFormatter(); df.dateStyle = .medium; df.timeStyle = .short
        ("Patient: \(context.patient)").draw(at: CGPoint(x: 72, y: 150), withAttributes: attrsSub)
        ("Session: \(df.string(from: context.sessionDate))").draw(at: CGPoint(x: 72, y: 180), withAttributes: attrsSub)
        if let logo = branding.logo { logo.draw(in: CGRect(x: rect.width - 172, y: 60, width: 100, height: 100)) }
    }

    private func drawMetrics(context: ReportContext, in rect: CGRect) {
        let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 14)]
        let startY: CGFloat = 72
        let leftX: CGFloat = 72
        let lineH: CGFloat = 22
        let rows = [
            ("Peak", String(format: "%.2f N", context.result.peak)),
            ("Runtime", String(format: "%.2f s", Double(context.result.tPeakMs - context.result.t0Ms)/1000.0)),
            ("TTP", "\(context.result.timeToPeakMs) ms"),
            ("RFD", String(format: "%.2f N/s", context.result.rfd)),
            ("Impulse", String(format: "%.2f N·s", context.result.impulse)),
            ("Fatigue", String(format: "%.0f%%", context.result.fatigueIndex * 100))
        ]
        ("Metrics").draw(at: CGPoint(x: leftX, y: startY), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 18)])
        for (i, r) in rows.enumerated() {
            ("\(r.0): \(r.1)").draw(at: CGPoint(x: leftX, y: startY + 30 + CGFloat(i)*lineH), withAttributes: attrs)
        }
    }

    private func drawChart(image: ReportImage, in rect: CGRect) {
        let target = CGRect(x: 72, y: 220, width: rect.width - 144, height: rect.height - 300)
        image.draw(in: target)
    }

    private func drawDevice(context: ReportContext, in rect: CGRect) {
        let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 14)]
        ("Device").draw(at: CGPoint(x: 72, y: 72), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 18)])
        ("Name: \(context.device.name)").draw(at: CGPoint(x: 72, y: 110), withAttributes: attrs)
        ("Firmware: \(context.device.firmwareVersion ?? "-")").draw(at: CGPoint(x: 72, y: 132), withAttributes: attrs)
        if let c = context.calibration {
            ("Calibration slope: \(String(format: "%.5f", c.slope))").draw(at: CGPoint(x: 72, y: 170), withAttributes: attrs)
            ("Intercept: \(String(format: "%.5f", c.intercept))").draw(at: CGPoint(x: 72, y: 192), withAttributes: attrs)
            if let a = c.quadratic { ("Quadratic a: \(String(format: "%.5f", a))").draw(at: CGPoint(x: 72, y: 214), withAttributes: attrs) }
        }
    }
}
#else
public final class PDFReportGenerator {
    public init() {}
    public func generatePDF(context: ReportContext, branding: ReportBranding, chartImage: ReportImage?) throws -> Data {
        throw ReportError.platformUnsupported
    }
}
#endif

public final class CSVExporter {
    public init() {}
    public func makeCSV(samples: [TimedSample], summary: TestResult) -> Data {
        var s = "timestamp_ms,force_N\n"
        for t in samples {
            s += "\(t.timestampMs),\(String(format: "%.6f", t.value))\n"
        }
        s += "# peak,ttp_ms,rfd,impulse,fatigue\n"
        s += "\(String(format: "%.6f", summary.peak)),\(summary.timeToPeakMs),\(String(format: "%.6f", summary.rfd)),\(String(format: "%.6f", summary.impulse)),\(String(format: "%.4f", summary.fatigueIndex))\n"
        return Data(s.utf8)
    }
}
