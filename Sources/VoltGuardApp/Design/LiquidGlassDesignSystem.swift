import SwiftUI
import VoltGuardCore

/// Semantic color tokens calibrated for Apple's Liquid Glass material system
/// across both Light and Dark appearances and Reduce Transparency modes.
enum VoltPalette {
    static let emerald = Color(red: 0.12, green: 0.78, blue: 0.48)
    static let amber = Color(red: 0.96, green: 0.62, blue: 0.14)
    static let crimson = Color(red: 0.94, green: 0.25, blue: 0.30)
    static let iceBlue = Color(red: 0.24, green: 0.62, blue: 0.98)

    @MainActor
    static func accent(for coordinator: GuardCoordinator) -> Color {
        switch coordinator.state {
        case .alarming:
            return crimson
        case .gracePeriod:
            return amber
        case .armed:
            return emerald
        case .idle:
            if coordinator.armOnceQueued {
                return amber
            }
            if coordinator.isReadyToGuardOnNextLock {
                return emerald
            }
            return .secondary
        }
    }

    static func color(for kind: IncidentKind) -> Color {
        switch kind {
        case .armed, .reconnectedInGrace, .alarmDismissed:
            return emerald
        case .unplugDetected:
            return amber
        case .alarmTriggered:
            return crimson
        case .disarmed, .testAlarm:
            return .secondary
        }
    }
}

/// Groups adjacent Liquid Glass elements so macOS 26+ renders cohesive optical
/// lensing and fluid morphing between neighboring controls.
struct AdaptiveGlassGroup<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    init(spacing: CGFloat = 10, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
    }
}

/// Applies native Apple Liquid Glass (`glassEffect`) on macOS 26+ with a refined
/// translucent fallback on macOS 13–15.
///
/// Follows Apple HIG: use for floating controls, pills, badges, and interactive chrome —
/// never stack glass-on-glass over another glass container.
struct LiquidGlassSurfaceModifier<S: InsettableShape>: ViewModifier {
    let tint: Color?
    let interactive: Bool
    let isClear: Bool
    let shape: S

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            let base: Glass = isClear ? .clear : .regular
            let tinted: Glass = tint.map { base.tint($0) } ?? base
            let resolved: Glass = interactive ? tinted.interactive() : tinted
            content.glassEffect(resolved, in: shape)
        } else {
            content
                .background(
                    shape
                        .fill(.ultraThinMaterial)
                        .overlay(
                            shape.fill((tint ?? .clear).opacity(tint == nil ? 0 : 0.14))
                        )
                )
                .overlay(
                    shape.strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.75)
                )
        }
    }
}

/// Calm translucent content plate for information cards placed alongside Liquid Glass controls.
/// Respects the HIG "No Glass-on-Glass" rule while preserving concentric corner harmony.
struct ContentPlateModifier: ViewModifier {
    let cornerRadius: CGFloat
    let tint: Color?

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            let shape = ConcentricRectangle(
                corners: .concentric(minimum: .fixed(cornerRadius)),
                isUniform: true
            )
            content
                .background(
                    shape
                        .fill(Color.primary.opacity(0.045))
                        .overlay(
                            shape.fill((tint ?? .clear).opacity(tint == nil ? 0 : 0.08))
                        )
                )
                .clipShape(shape)
                .overlay(
                    shape.stroke(
                        (tint ?? Color.primary).opacity(tint == nil ? 0.09 : 0.24),
                        lineWidth: 0.75
                    )
                )
        } else {
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            content
                .background(
                    shape
                        .fill(Color(nsColor: .controlBackgroundColor).opacity(0.62))
                        .overlay(
                            shape.fill((tint ?? .clear).opacity(tint == nil ? 0 : 0.08))
                        )
                )
                .overlay(
                    shape.strokeBorder(
                        (tint ?? Color.primary).opacity(tint == nil ? 0.08 : 0.22),
                        lineWidth: 0.75
                    )
                )
        }
    }
}

extension View {
    func liquidGlass<S: InsettableShape>(
        tint: Color? = nil,
        interactive: Bool = false,
        clear: Bool = false,
        in shape: S
    ) -> some View {
        modifier(
            LiquidGlassSurfaceModifier(
                tint: tint,
                interactive: interactive,
                isClear: clear,
                shape: shape
            )
        )
    }

    func liquidGlassCapsule(
        tint: Color? = nil,
        interactive: Bool = false,
        clear: Bool = false
    ) -> some View {
        liquidGlass(tint: tint, interactive: interactive, clear: clear, in: Capsule())
    }

    func contentPlate(cornerRadius: CGFloat = 14, tint: Color? = nil) -> some View {
        modifier(ContentPlateModifier(cornerRadius: cornerRadius, tint: tint))
    }

    @ViewBuilder
    func adaptiveGlassButton(prominent: Bool = false, tint: Color? = nil) -> some View {
        if #available(macOS 26.0, *) {
            if prominent {
                self
                    .buttonStyle(.glassProminent)
                    .tint(tint)
            } else {
                self
                    .buttonStyle(.glass)
                    .tint(tint)
            }
        } else {
            if prominent {
                self
                    .buttonStyle(.borderedProminent)
                    .tint(tint)
            } else {
                self
                    .buttonStyle(.bordered)
                    .tint(tint)
            }
        }
    }

    @ViewBuilder
    func adaptiveGlassID<ID: Hashable & Sendable>(_ id: ID, in namespace: Namespace.ID) -> some View {
        if #available(macOS 26.0, *) {
            self.glassEffectID(id, in: namespace)
        } else {
            self
        }
    }

    @ViewBuilder
    func adaptiveSymbolReplace() -> some View {
        if #available(macOS 14.0, *) {
            self.contentTransition(.symbolEffect(.replace))
        } else {
            self
        }
    }

    @ViewBuilder
    func adaptiveConcentricContainer(cornerRadius: CGFloat = 22) -> some View {
        if #available(macOS 26.0, *) {
            self.containerShape(.rect(cornerRadius: cornerRadius))
        } else {
            self
        }
    }
}
