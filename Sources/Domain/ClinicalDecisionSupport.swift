import Foundation

/// Clinical decision support system providing evidence-based recommendations
public struct ClinicalDecisionSupport {
    public init() {}

    // MARK: - Assessment Types

    public enum AssessmentType {
        case returnToPlay
        case injuryRisk
        case rehabilitation
        case performance
    }

    public struct ClinicalAssessment {
        public let score: Double // 0-100
        public let category: Category
        public let recommendations: [Recommendation]
        public let warnings: [Warning]
        public let insights: [Insight]
        public let returnToPlayReadiness: ReturnToPlayStatus?

        public init(score: Double, category: Category, recommendations: [Recommendation], warnings: [Warning], insights: [Insight], returnToPlayReadiness: ReturnToPlayStatus?) {
            self.score = score
            self.category = category
            self.recommendations = recommendations
            self.warnings = warnings
            self.insights = insights
            self.returnToPlayReadiness = returnToPlayReadiness
        }

        public enum Category {
            case excellent
            case good
            case fair
            case poor
            case critical

            public var color: String {
                switch self {
                case .excellent: return "green"
                case .good: return "blue"
                case .fair: return "orange"
                case .poor: return "red"
                case .critical: return "purple"
                }
            }

            public var label: String {
                switch self {
                case .excellent: return "Excellent"
                case .good: return "Good"
                case .fair: return "Fair"
                case .poor: return "Needs Attention"
                case .critical: return "Critical - Consult Clinician"
                }
            }
        }
    }

    public struct Recommendation {
        public let title: String
        public let description: String
        public let priority: Priority
        public let icon: String

        public enum Priority {
            case high
            case medium
            case low

            public var color: String {
                switch self {
                case .high: return "red"
                case .medium: return "orange"
                case .low: return "blue"
                }
            }
        }

        public init(title: String, description: String, priority: Priority, icon: String) {
            self.title = title
            self.description = description
            self.priority = priority
            self.icon = icon
        }
    }

    public struct Warning {
        public let message: String
        public let severity: Severity
        public let icon: String

        public enum Severity {
            case critical
            case high
            case medium

            public var color: String {
                switch self {
                case .critical: return "red"
                case .high: return "orange"
                case .medium: return "yellow"
                }
            }
        }

        public init(message: String, severity: Severity, icon: String = "exclamationmark.triangle.fill") {
            self.message = message
            self.severity = severity
            self.icon = icon
        }
    }

    public struct Insight {
        public let title: String
        public let description: String
        public let metric: String?
        public let icon: String

        public init(title: String, description: String, metric: String? = nil, icon: String) {
            self.title = title
            self.description = description
            self.metric = metric
            self.icon = icon
        }
    }

    public struct ReturnToPlayStatus {
        public let percentage: Double // 0-100
        public let stage: Stage
        public let criteria: [Criterion]
        public let estimatedTimeToReturn: String?

        public enum Stage {
            case notReady
            case beginning // <50%
            case progressing // 50-80%
            case nearReady // 80-90%
            case ready // >90%

            public var label: String {
                switch self {
                case .notReady: return "Not Ready"
                case .beginning: return "Beginning Recovery"
                case .progressing: return "Progressing Well"
                case .nearReady: return "Nearly Ready"
                case .ready: return "Ready to Return"
                }
            }

            public var color: String {
                switch self {
                case .notReady: return "red"
                case .beginning: return "orange"
                case .progressing: return "yellow"
                case .nearReady: return "blue"
                case .ready: return "green"
                }
            }
        }

        public struct Criterion {
            public let name: String
            public let met: Bool
            public let currentValue: Double?
            public let targetValue: Double?

            public init(name: String, met: Bool, currentValue: Double? = nil, targetValue: Double? = nil) {
                self.name = name
                self.currentValue = currentValue
                self.targetValue = targetValue
                self.met = met
            }
        }

        public init(percentage: Double, stage: Stage, criteria: [Criterion], estimatedTimeToReturn: String?) {
            self.percentage = percentage
            self.stage = stage
            self.criteria = criteria
            self.estimatedTimeToReturn = estimatedTimeToReturn
        }
    }

    // MARK: - Assessment Methods

    public func assessPerformance(
        current: TestResult,
        baseline: TestResult?,
        normatives: NormativeData,
        asymmetry: Double? = nil
    ) -> ClinicalAssessment {
        var recommendations: [Recommendation] = []
        var warnings: [Warning] = []
        var insights: [Insight] = []

        // Calculate percentile
        let peakPercentile = calculatePercentile(value: current.peak, normatives: normatives.peak)
        let rfdPercentile = calculatePercentile(value: current.rfd, normatives: normatives.rfd)

        // Overall score
        let score = (peakPercentile + rfdPercentile) / 2.0

        // Category
        let category: ClinicalAssessment.Category
        if score >= 75 {
            category = .excellent
        } else if score >= 50 {
            category = .good
        } else if score >= 25 {
            category = .fair
        } else {
            category = .poor
        }

        // Insights
        if let baseline = baseline {
            let peakChange = ((current.peak - baseline.peak) / baseline.peak) * 100
            if peakChange > 10 {
                insights.append(Insight(
                    title: "Significant Improvement",
                    description: "Peak force increased \(String(format: "%.1f%%", peakChange)) from baseline",
                    metric: String(format: "%.1f%%", peakChange),
                    icon: "arrow.up.circle.fill"
                ))
            } else if peakChange < -10 {
                warnings.append(Warning(
                    message: "Peak force declined \(String(format: "%.1f%%", abs(peakChange))) from baseline",
                    severity: .high
                ))
            }
        }

        // RFD Analysis
        if current.timeToPeakMs < 300 {
            insights.append(Insight(
                title: "Explosive Strength",
                description: "Very rapid force development (< 300ms to peak)",
                metric: "\(current.timeToPeakMs)ms",
                icon: "bolt.fill"
            ))
        } else if current.timeToPeakMs > 1000 {
            recommendations.append(Recommendation(
                title: "Improve Rate of Force Development",
                description: "Focus on explosive, ballistic exercises to reduce time to peak",
                priority: .medium,
                icon: "timer"
            ))
        }

        // Asymmetry warnings
        if let asym = asymmetry {
            if asym > 15 {
                warnings.append(Warning(
                    message: "Significant bilateral asymmetry detected (\(String(format: "%.1f%%", asym)))",
                    severity: .high
                ))
                recommendations.append(Recommendation(
                    title: "Address Asymmetry",
                    description: "Focus on unilateral strengthening of weaker limb",
                    priority: .high,
                    icon: "arrow.left.and.right"
                ))
            } else if asym > 10 {
                warnings.append(Warning(
                    message: "Moderate bilateral asymmetry (\(String(format: "%.1f%%", asym)))",
                    severity: .medium
                ))
            }
        }

        // Fatigue analysis
        if current.fatigueIndex < 0.6 {
            warnings.append(Warning(
                message: "High fatigue during test (force dropped to \(Int(current.fatigueIndex * 100))% of peak)",
                severity: .medium
            ))
            recommendations.append(Recommendation(
                title: "Improve Muscular Endurance",
                description: "Incorporate sustained isometric holds and endurance training",
                priority: .medium,
                icon: "figure.strengthtraining.traditional"
            ))
        }

        // Performance-based recommendations
        if score < 50 {
            recommendations.append(Recommendation(
                title: "Below Average Performance",
                description: "Current metrics are below 50th percentile. Consider progressive overload training",
                priority: .high,
                icon: "chart.line.uptrend.xyaxis"
            ))
        }

        return ClinicalAssessment(
            score: score,
            category: category,
            recommendations: recommendations,
            warnings: warnings,
            insights: insights,
            returnToPlayReadiness: nil
        )
    }

    public func assessReturnToPlay(
        current: TestResult,
        healthyBaseline: TestResult,
        contralateral: TestResult?,
        normatives: NormativeData
    ) -> ClinicalAssessment {
        var criteria: [ReturnToPlayStatus.Criterion] = []
        var warnings: [Warning] = []
        var recommendations: [Recommendation] = []

        // Criterion 1: 90% of healthy baseline
        let baselineRecovery = (current.peak / healthyBaseline.peak) * 100
        criteria.append(ReturnToPlayStatus.Criterion(
            name: "≥90% of baseline strength",
            met: baselineRecovery >= 90,
            currentValue: baselineRecovery,
            targetValue: 90
        ))

        // Criterion 2: <10% asymmetry
        if let contra = contralateral {
            let asymmetry = abs(current.peak - contra.peak) / max(current.peak, contra.peak) * 100
            criteria.append(ReturnToPlayStatus.Criterion(
                name: "<10% bilateral asymmetry",
                met: asymmetry < 10,
                currentValue: asymmetry,
                targetValue: 10
            ))

            if asymmetry >= 15 {
                warnings.append(Warning(
                    message: "Asymmetry exceeds safe threshold for return to play",
                    severity: .critical
                ))
            }
        }

        // Criterion 3: RFD recovery
        let rfdRecovery = (current.rfd / healthyBaseline.rfd) * 100
        criteria.append(ReturnToPlayStatus.Criterion(
            name: "≥85% of baseline RFD",
            met: rfdRecovery >= 85,
            currentValue: rfdRecovery,
            targetValue: 85
        ))

        // Criterion 4: Above 25th percentile
        let percentile = calculatePercentile(value: current.peak, normatives: normatives.peak)
        criteria.append(ReturnToPlayStatus.Criterion(
            name: "Above 25th percentile",
            met: percentile >= 25,
            currentValue: percentile,
            targetValue: 25
        ))

        // Calculate overall readiness
        let metCount = criteria.filter(\.met).count
        let readinessPercentage = (Double(metCount) / Double(criteria.count)) * 100

        let stage: ReturnToPlayStatus.Stage
        let category: ClinicalAssessment.Category

        if readinessPercentage >= 90 {
            stage = .ready
            category = .excellent
        } else if readinessPercentage >= 75 {
            stage = .nearReady
            category = .good
            recommendations.append(Recommendation(
                title: "Nearly Ready",
                description: "Continue current program, focus on remaining deficits",
                priority: .medium,
                icon: "checkmark.circle"
            ))
        } else if readinessPercentage >= 50 {
            stage = .progressing
            category = .fair
            recommendations.append(Recommendation(
                title: "Progressing Well",
                description: "Continue rehabilitation program with gradual progression",
                priority: .medium,
                icon: "arrow.up.forward"
            ))
        } else if readinessPercentage >= 25 {
            stage = .beginning
            category = .poor
            recommendations.append(Recommendation(
                title: "Early Stage Recovery",
                description: "Focus on foundational strength and movement quality",
                priority: .high,
                icon: "figure.walk"
            ))
        } else {
            stage = .notReady
            category = .critical
            warnings.append(Warning(
                message: "Not ready for return to play - significant deficits remain",
                severity: .critical
            ))
        }

        // Estimated time
        let estimatedTime: String?
        if readinessPercentage < 50 {
            estimatedTime = "6-8 weeks"
        } else if readinessPercentage < 75 {
            estimatedTime = "2-4 weeks"
        } else if readinessPercentage < 90 {
            estimatedTime = "1-2 weeks"
        } else {
            estimatedTime = "Ready now"
        }

        let rtpStatus = ReturnToPlayStatus(
            percentage: readinessPercentage,
            stage: stage,
            criteria: criteria,
            estimatedTimeToReturn: estimatedTime
        )

        return ClinicalAssessment(
            score: readinessPercentage,
            category: category,
            recommendations: recommendations,
            warnings: warnings,
            insights: [],
            returnToPlayReadiness: rtpStatus
        )
    }

    public func assessInjuryRisk(
        current: TestResult,
        historical: [TestResult],
        asymmetry: Double?
    ) -> ClinicalAssessment {
        var warnings: [Warning] = []
        var recommendations: [Recommendation] = []
        var insights: [Insight] = []

        // Calculate trend
        let scores = historical.map(\.peak)
        let isImproving = scores.count > 1 && scores.last! > scores.first!

        // Risk factor 1: Asymmetry
        if let asym = asymmetry {
            if asym > 20 {
                warnings.append(Warning(
                    message: "Critical asymmetry - high injury risk",
                    severity: .critical
                ))
                recommendations.append(Recommendation(
                    title: "Immediate Intervention Required",
                    description: "Significant bilateral deficit increases injury risk. Consult with clinician.",
                    priority: .high,
                    icon: "cross.case.fill"
                ))
            }
        }

        // Risk factor 2: Declining performance
        if !isImproving && historical.count >= 3 {
            warnings.append(Warning(
                message: "Declining strength trend detected",
                severity: .high
            ))
            recommendations.append(Recommendation(
                title: "Monitor for Overtraining",
                description: "Declining performance may indicate fatigue or overtraining",
                priority: .high,
                icon: "bed.double.fill"
            ))
        }

        // Risk factor 3: Poor fatigue index
        if current.fatigueIndex < 0.5 {
            warnings.append(Warning(
                message: "Poor muscular endurance (fatigue index < 50%)",
                severity: .medium
            ))
        }

        // Risk factor 4: Very low RFD
        if current.rfd < 1.0 {
            insights.append(Insight(
                title: "Low Explosive Strength",
                description: "Low RFD may increase risk during rapid movements",
                icon: "exclamationmark.circle"
            ))
        }

        let riskScore: Double
        if warnings.isEmpty {
            riskScore = 20 // Low risk
        } else if warnings.filter({ $0.severity == .critical }).isEmpty {
            riskScore = 50 // Moderate risk
        } else {
            riskScore = 80 // High risk
        }

        let category: ClinicalAssessment.Category
        if riskScore < 30 {
            category = .excellent
        } else if riskScore < 60 {
            category = .good
        } else {
            category = .poor
        }

        return ClinicalAssessment(
            score: 100 - riskScore,
            category: category,
            recommendations: recommendations,
            warnings: warnings,
            insights: insights,
            returnToPlayReadiness: nil
        )
    }

    // MARK: - Helpers

    private func calculatePercentile(value: Double, normatives: PercentileData) -> Double {
        if value >= normatives.p75 {
            return 75 + (value - normatives.p75) / (normatives.max - normatives.p75) * 25
        }
        if value >= normatives.p50 {
            return 50 + (value - normatives.p50) / (normatives.p75 - normatives.p50) * 25
        }
        if value >= normatives.p25 {
            return 25 + (value - normatives.p25) / (normatives.p50 - normatives.p25) * 25
        }
        return (value - normatives.min) / (normatives.p25 - normatives.min) * 25
    }
}

// MARK: - Normative Data

public struct PercentileData {
    public let min: Double
    public let p25: Double
    public let p50: Double
    public let p75: Double
    public let max: Double

    public init(min: Double, p25: Double, p50: Double, p75: Double, max: Double) {
        self.min = min
        self.p25 = p25
        self.p50 = p50
        self.p75 = p75
        self.max = max
    }
}

public struct NormativeData {
    public let peak: PercentileData
    public let rfd: PercentileData
    public let impulse: PercentileData

    public init(peak: PercentileData, rfd: PercentileData, impulse: PercentileData) {
        self.peak = peak
        self.rfd = rfd
        self.impulse = impulse
    }

    // Default normatives for adult quadriceps testing
    public static let adultQuadriceps = NormativeData(
        peak: PercentileData(min: 0.5, p25: 1.2, p50: 1.8, p75: 2.4, max: 3.5),
        rfd: PercentileData(min: 0.5, p25: 2.0, p50: 4.0, p75: 6.0, max: 10.0),
        impulse: PercentileData(min: 0.2, p25: 1.0, p50: 2.0, p75: 3.5, max: 6.0)
    )
}
