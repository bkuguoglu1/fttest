import Foundation
import DeviceKit
import Domain
import Persistence

@MainActor
public final class CalibrationWizardViewModel: ObservableObject {
    private let devicesRepo: DevicesCoreDataRepository
    private let stack: CoreDataStack
    private let deviceId: Identifier
    private let deviceManager: DeviceManaging

    @Published public var points: [CalibrationPoint] = []
    @Published public var preferQuadratic: Bool = false
    @Published public var rmse: Double = 0
    @Published public var warning: String?
    @Published public var fitted: Calibration?

    public init(stack: CoreDataStack, deviceId: Identifier, deviceManager: DeviceManaging) {
        self.stack = stack
        self.deviceId = deviceId
        self.deviceManager = deviceManager
        self.devicesRepo = DevicesCoreDataRepository(stack: stack)
    }

    public func addPoint(appliedN: Double, measuredN: Double) {
        points.append(CalibrationPoint(appliedN: appliedN, rawN: measuredN))
    }

    public func fit() {
        guard points.count >= 2 else { return }
        do {
            let result = try fitCalibration(points: points, preferQuadratic: preferQuadratic)
            rmse = result.residualRMSE
            if rmse > 1.0 { // heuristic warning threshold in N
                warning = "High residuals (RMSE > 1N). Check setup and try again."
            } else {
                warning = nil
            }
            let degree = result.kind == .quadratic ? 2 : 1
            fitted = Calibration(deviceId: deviceId, slope: result.slope, intercept: result.intercept, quadratic: result.quadratic, degree: degree)
        } catch {
            warning = "Fit failed. Add more points and retry."
        }
    }

    public func save() async throws {
        guard let fitted else { return }
        try await devicesRepo.saveCalibration(fitted)
        await deviceManager.setCalibration(fitted)
    }
}
