import SwiftUI
import Domain
import StreamKit

/// Displays clinical decision support insights and recommendations
public struct ClinicalInsightsView: View {
    public let assessment: ClinicalDecisionSupport.ClinicalAssessment

    public init(assessment: ClinicalDecisionSupport.ClinicalAssessment) {
        self.assessment = assessment
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Overall score card
                overallScoreCard

                // Return to play status (if available)
                if let rtp = assessment.returnToPlayReadiness {
                    returnToPlayCard(rtp)
                }

                // Warnings (if any)
                if !assessment.warnings.isEmpty {
                    warningsSection
                }

                // Insights
                if !assessment.insights.isEmpty {
                    insightsSection
                }

                // Recommendations
                if !assessment.recommendations.isEmpty {
                    recommendationsSection
                }
            }
            .padding()
        }
        .navigationTitle("Clinical Insights")
    }

    // MARK: - Overall Score

    private var overallScoreCard: some View {
        VStack(spacing: 16) {
            // Score gauge
            ZStack {
                Circle()
                    .stroke(Color.gray.opacity(0.2), lineWidth: 20)
                    .frame(width: 150, height: 150)

                Circle()
                    .trim(from: 0, to: assessment.score / 100)
                    .stroke(categoryColor(assessment.category), style: StrokeStyle(lineWidth: 20, lineCap: .round))
                    .frame(width: 150, height: 150)
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 1.0), value: assessment.score)

                VStack(spacing: 4) {
                    Text("\(Int(assessment.score))")
                        .font(.system(size: 48, weight: .bold))
                        .foregroundStyle(categoryColor(assessment.category))
                    Text("/ 100")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            // Category label
            Text(assessment.category.label)
                .font(.title3)
                .bold()
                .foregroundStyle(categoryColor(assessment.category))

            Text(categoryDescription(assessment.category))
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.gray.opacity(0.05)))
    }

    // MARK: - Return to Play

    private func returnToPlayCard(_ rtp: ClinicalDecisionSupport.ReturnToPlayStatus) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "figure.walk")
                    .font(.title2)
                    .foregroundStyle(stageColor(rtp.stage))
                Text("Return to Play Assessment")
                    .font(.headline)
            }

            // Stage
            HStack {
                Text(rtp.stage.label)
                    .font(.title3)
                    .bold()
                    .foregroundStyle(stageColor(rtp.stage))
                Spacer()
                if let eta = rtp.estimatedTimeToReturn {
                    VStack(alignment: .trailing) {
                        Text("Estimated Time")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(eta)
                            .font(.caption)
                            .bold()
                    }
                }
            }

            // Progress bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(Color.gray.opacity(0.2))
                        .frame(height: 8)
                        .cornerRadius(4)

                    Rectangle()
                        .fill(stageColor(rtp.stage))
                        .frame(width: geo.size.width * (rtp.percentage / 100), height: 8)
                        .cornerRadius(4)
                        .animation(.easeInOut, value: rtp.percentage)
                }
            }
            .frame(height: 8)

            Text("\(Int(rtp.percentage))% Ready")
                .font(.caption)
                .foregroundStyle(.secondary)

            // Criteria checklist
            VStack(alignment: .leading, spacing: 10) {
                Text("Criteria").font(.subheadline).bold()

                ForEach(Array(rtp.criteria.enumerated()), id: \.offset) { _, criterion in
                    criterionRow(criterion)
                }
            }
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.gray.opacity(0.05)))
    }

    private func criterionRow(_ criterion: ClinicalDecisionSupport.ReturnToPlayStatus.Criterion) -> some View {
        HStack(spacing: 12) {
            Image(systemName: criterion.met ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(criterion.met ? .green : .gray)
                .font(.title3)

            VStack(alignment: .leading, spacing: 2) {
                Text(criterion.name)
                    .font(.subheadline)

                if let current = criterion.currentValue, let target = criterion.targetValue {
                    HStack(spacing: 4) {
                        Text("Current:")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(String(format: "%.1f", current))
                            .font(.caption2)
                            .bold()
                        Text("/")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(String(format: "%.1f", target))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer()
        }
        .padding(.vertical, 4)
    }

    // MARK: - Warnings

    private var warningsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                Text("Warnings")
                    .font(.headline)
            }

            ForEach(Array(assessment.warnings.enumerated()), id: \.offset) { _, warning in
                warningCard(warning)
            }
        }
    }

    private func warningCard(_ warning: ClinicalDecisionSupport.Warning) -> some View {
        HStack(spacing: 12) {
            Image(systemName: warning.icon)
                .font(.title3)
                .foregroundStyle(severityColor(warning.severity))

            Text(warning.message)
                .font(.subheadline)

            Spacer()
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(severityColor(warning.severity).opacity(0.1))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(severityColor(warning.severity).opacity(0.3), lineWidth: 1)
        )
    }

    // MARK: - Insights

    private var insightsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "lightbulb.fill")
                    .foregroundStyle(.blue)
                Text("Key Insights")
                    .font(.headline)
            }

            ForEach(Array(assessment.insights.enumerated()), id: \.offset) { _, insight in
                insightCard(insight)
            }
        }
    }

    private func insightCard(_ insight: ClinicalDecisionSupport.Insight) -> some View {
        HStack(spacing: 12) {
            Image(systemName: insight.icon)
                .font(.title3)
                .foregroundStyle(.blue)

            VStack(alignment: .leading, spacing: 4) {
                Text(insight.title)
                    .font(.subheadline)
                    .bold()
                Text(insight.description)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if let metric = insight.metric {
                    Text(metric)
                        .font(.caption)
                        .bold()
                        .foregroundStyle(.blue)
                }
            }

            Spacer()
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.blue.opacity(0.05))
        )
    }

    // MARK: - Recommendations

    private var recommendationsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "list.clipboard.fill")
                    .foregroundStyle(.green)
                Text("Recommendations")
                    .font(.headline)
            }

            ForEach(Array(assessment.recommendations.enumerated()), id: \.offset) { _, recommendation in
                recommendationCard(recommendation)
            }
        }
    }

    private func recommendationCard(_ rec: ClinicalDecisionSupport.Recommendation) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 4) {
                Image(systemName: rec.icon)
                    .font(.title3)
                    .foregroundStyle(priorityColor(rec.priority))

                Text(rec.priority == .high ? "!" : rec.priority == .medium ? "•" : "")
                    .font(.caption2)
                    .bold()
                    .foregroundStyle(priorityColor(rec.priority))
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(rec.title)
                        .font(.subheadline)
                        .bold()
                    Spacer()
                    priorityBadge(rec.priority)
                }

                Text(rec.description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(priorityColor(rec.priority).opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(priorityColor(rec.priority).opacity(0.2), lineWidth: 1)
        )
    }

    private func priorityBadge(_ priority: ClinicalDecisionSupport.Recommendation.Priority) -> some View {
        Text(priority == .high ? "High" : priority == .medium ? "Med" : "Low")
            .font(.caption2)
            .bold()
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(priorityColor(priority).opacity(0.2)))
            .foregroundStyle(priorityColor(priority))
    }

    // MARK: - Helpers

    private func categoryColor(_ category: ClinicalDecisionSupport.ClinicalAssessment.Category) -> Color {
        switch category {
        case .excellent: return .green
        case .good: return .blue
        case .fair: return .orange
        case .poor: return .red
        case .critical: return .purple
        }
    }

    private func categoryDescription(_ category: ClinicalDecisionSupport.ClinicalAssessment.Category) -> String {
        switch category {
        case .excellent: return "Performance exceeds expectations"
        case .good: return "Performance meets standards"
        case .fair: return "Performance shows room for improvement"
        case .poor: return "Performance needs attention"
        case .critical: return "Consult with healthcare provider"
        }
    }

    private func stageColor(_ stage: ClinicalDecisionSupport.ReturnToPlayStatus.Stage) -> Color {
        switch stage {
        case .notReady: return .red
        case .beginning: return .orange
        case .progressing: return .yellow
        case .nearReady: return .blue
        case .ready: return .green
        }
    }

    private func severityColor(_ severity: ClinicalDecisionSupport.Warning.Severity) -> Color {
        switch severity {
        case .critical: return .red
        case .high: return .orange
        case .medium: return .yellow
        }
    }

    private func priorityColor(_ priority: ClinicalDecisionSupport.Recommendation.Priority) -> Color {
        switch priority {
        case .high: return .red
        case .medium: return .orange
        case .low: return .blue
        }
    }
}

// MARK: - Preview

#Preview {
    let assessment = ClinicalDecisionSupport.ClinicalAssessment(
        score: 75,
        category: .good,
        recommendations: [
            ClinicalDecisionSupport.Recommendation(
                title: "Improve RFD",
                description: "Focus on explosive movements",
                priority: .medium,
                icon: "bolt.fill"
            )
        ],
        warnings: [
            ClinicalDecisionSupport.Warning(
                message: "Moderate bilateral asymmetry detected",
                severity: .medium
            )
        ],
        insights: [
            ClinicalDecisionSupport.Insight(
                title: "Strong Baseline",
                description: "Peak force in 70th percentile",
                metric: "70th",
                icon: "star.fill"
            )
        ],
        returnToPlayReadiness: ClinicalDecisionSupport.ReturnToPlayStatus(
            percentage: 85,
            stage: .nearReady,
            criteria: [
                ClinicalDecisionSupport.ReturnToPlayStatus.Criterion(
                    name: "≥90% of baseline",
                    met: true,
                    currentValue: 92,
                    targetValue: 90
                ),
                ClinicalDecisionSupport.ReturnToPlayStatus.Criterion(
                    name: "<10% asymmetry",
                    met: false,
                    currentValue: 12,
                    targetValue: 10
                )
            ],
            estimatedTimeToReturn: "1-2 weeks"
        )
    )

    NavigationStack {
        ClinicalInsightsView(assessment: assessment)
    }
}
