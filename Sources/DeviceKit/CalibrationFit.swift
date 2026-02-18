import Foundation

public struct CalibrationPoint: Sendable, Equatable {
    public let appliedN: Double // known load
    public let rawN: Double     // measured from device (converted from mN)
    public init(appliedN: Double, rawN: Double) {
        self.appliedN = appliedN
        self.rawN = rawN
    }
}

public enum CalibrationFitKind: Int, Sendable { case linear = 1, quadratic = 2 }

public struct CalibrationFitResult: Sendable, Equatable {
    public let kind: CalibrationFitKind
    public let intercept: Double
    public let slope: Double
    public let quadratic: Double?
    public let residualRMSE: Double
}

public enum CalibrationFitError: Error { case insufficientPoints }

public func fitCalibration(points: [CalibrationPoint], preferQuadratic: Bool) throws -> CalibrationFitResult {
    precondition(points.count >= 2)
    if preferQuadratic && points.count >= 3 {
        // Quadratic least squares: y = a x^2 + b x + c, with x = raw, y = applied
        let n = Double(points.count)
        var s1=0.0, sx=0.0, sx2=0.0, sx3=0.0, sx4=0.0, sy=0.0, sxy=0.0, sx2y=0.0
        for p in points {
            let x = p.rawN
            let y = p.appliedN
            let x2 = x*x
            let x3 = x2*x
            let x4 = x2*x2
            s1 += 1
            sx += x
            sx2 += x2
            sx3 += x3
            sx4 += x4
            sy += y
            sxy += x*y
            sx2y += x2*y
        }
        // Solve 3x3 normal equations using Cramer's rule or Gaussian elimination
        let A = [
            [s1,  sx,  sx2],
            [sx,  sx2, sx3],
            [sx2, sx3, sx4]
        ]
        let B = [sy, sxy, sx2y]
        func det3(_ m: [[Double]]) -> Double {
            m[0][0]*(m[1][1]*m[2][2]-m[1][2]*m[2][1]) - m[0][1]*(m[1][0]*m[2][2]-m[1][2]*m[2][0]) + m[0][2]*(m[1][0]*m[2][1]-m[1][1]*m[2][0])
        }
        let dA = det3(A)
        guard abs(dA) > 1e-12 else { throw CalibrationFitError.insufficientPoints }
        var A_c = A; A_c[0][0]=B[0]; A_c[1][0]=B[1]; A_c[2][0]=B[2]; let dC = det3(A_c)
        var A_b = A; A_b[0][1]=B[0]; A_b[1][1]=B[1]; A_b[2][1]=B[2]; let dB = det3(A_b)
        var A_a = A; A_a[0][2]=B[0]; A_a[1][2]=B[1]; A_a[2][2]=B[2]; let dA2 = det3(A_a)
        let c = dC/dA
        let b = dB/dA
        let a = dA2/dA
        let rmse = sqrt(points.map { pow((a*$0.rawN*$0.rawN + b*$0.rawN + c) - $0.appliedN, 2) }.reduce(0,+) / n)
        return CalibrationFitResult(kind: .quadratic, intercept: c, slope: b, quadratic: a, residualRMSE: rmse)
    } else {
        // Linear least squares: y = b x + c
        let n = Double(points.count)
        let sx = points.map{ $0.rawN }.reduce(0,+)
        let sy = points.map{ $0.appliedN }.reduce(0,+)
        let sxx = points.map{ $0.rawN*$0.rawN }.reduce(0,+)
        let sxy = points.map{ $0.rawN*$0.appliedN }.reduce(0,+)
        let denom = (n*sxx - sx*sx)
        guard abs(denom) > 1e-12 else { throw CalibrationFitError.insufficientPoints }
        let b = (n*sxy - sx*sy)/denom
        let c = (sy - b*sx)/n
        let rmse = sqrt(points.map { pow((b*$0.rawN + c) - $0.appliedN, 2) }.reduce(0,+) / n)
        return CalibrationFitResult(kind: .linear, intercept: c, slope: b, quadratic: nil, residualRMSE: rmse)
    }
}
