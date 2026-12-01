import AppKit
import ServiceManagement
import SwiftUI

// MARK: - Page scaffold

/// Scrolling page with a serif title, used by the secondary sections.
struct Page<Content: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(title)
                        .font(Theme.display(40))
                    if let subtitle {
                        Text(subtitle)
                            .font(Theme.text(15))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                content
            }
            .frame(maxWidth: 780, alignment: .leading)
            .padding(.horizontal, 36)
            .padding(.top, 12)
            .padding(.bottom, 36)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Section heading inside a page.
struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(Theme.display(26))
            .padding(.top, 4)
    }
}

// MARK: - Cómo funciona

struct HowToView: View {
    var body: some View {
        Page(title: "Cómo funciona",
             subtitle: "Dictado convierte tu voz en texto y lo pega donde tengas el cursor. Todo ocurre en este Mac.") {
            // The three steps of a dictation (a real sequence, so numbered).
            HStack(alignment: .top, spacing: 14) {
                step(1, title: "Mantén ⌥ derecho",
                     detail: "Empieza a grabar al instante. Abajo aparece la píldora con tu voz en ondas.") {
                    Keycap(label: "⌥")
                }
                step(2, title: "Habla con normalidad",
                     detail: "En castellano, catalán o inglés, aunque los mezcles. La puntuación la pone el modelo.") {
                    Image(systemName: "waveform").font(.system(size: 22, weight: .medium))
                }
                step(3, title: "Suelta y se pega",
                     detail: "En menos de un segundo el texto aparece en la app que tengas delante.") {
                    Image(systemName: "text.cursor").font(.system(size: 22, weight: .medium))
                }
            }

            SectionTitle("Otros gestos")
            VStack(spacing: 0) {
                gesture(keys: ["⌥", "espacio"], title: "Manos libres",
                        detail: "Graba sin mantener la tecla. Pulsa ⌥ otra vez, o el ✓ de la píldora, para terminar.")
                divider
                gesture(keys: ["esc"], title: "Descartar",
                        detail: "Cancela la grabación. No se pega nada.")
                divider
                gesture(keys: ["⌘", "F"], title: "Buscar en el historial",
                        detail: "Con esta ventana delante, salta al buscador de tus dictados.")
            }
            .card()

            SectionTitle("Qué pasa por dentro")
            HStack(alignment: .top, spacing: 0) {
                stage("mic", "Micrófono", "16 kHz, solo en memoria")
                arrow
                stage("cpu", "Whisper en tu Mac", "large-v3 turbo en el Neural Engine")
                arrow
                stage("sparkles", "Limpieza", "Quita ruidos y frases inventadas")
                arrow
                stage("doc.on.clipboard", "Pegado", "⌘V en la app activa")
            }
            .padding(20)
            .card()

            HStack(alignment: .top, spacing: 14) {
                note(symbol: "lock", title: "Privado",
                     text: "El audio no se guarda en disco ni sale del Mac. No hay cuentas, servidores ni suscripción.")
                note(symbol: "bolt", title: "Rápido",
                     text: "El modelo se queda cargado en memoria: unos 0,6 s para una frase y alrededor de 1 s para 15 s de voz.")
                note(symbol: "clock.arrow.circlepath", title: "Con memoria",
                     text: "Cada dictado se guarda en el historial de este Mac. Puedes copiarlo o borrarlo cuando quieras.")
            }

            SectionTitle("Si algo no va")
            VStack(alignment: .leading, spacing: 10) {
                tip("¿No aparece la píldora al pulsar ⌥?", "Revisa el permiso de Accesibilidad en Ajustes.")
                tip("¿La píldora sale pero no escribe nada?", "Revisa el permiso de micrófono.")
                tip("¿La primera vez tarda mucho?", "El modelo se prepara una sola vez, unos 2 minutos.")
            }
        }
    }

    private var divider: some View {
        Rectangle().fill(Theme.hairline).frame(height: 1).padding(.leading, 18)
    }

    private var arrow: some View {
        Image(systemName: "arrow.right")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.tertiary)
            .padding(.top, 12)
            .frame(width: 26)
    }

    private func step<Icon: View>(_ number: Int, title: String, detail: String,
                                  @ViewBuilder icon: () -> Icon) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                Text("\(number)")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.accent)
                Spacer()
                icon().foregroundStyle(.secondary)
            }
            Text(title).font(Theme.text(14.5, .semibold))
            Text(detail)
                .font(Theme.text(12.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card()
    }

    private func gesture(keys: [String], title: String, detail: String) -> some View {
        HStack(alignment: .center, spacing: 16) {
            HStack(spacing: 4) {
                ForEach(Array(keys.enumerated()), id: \.offset) { index, key in
                    if index > 0 { Text("+").font(Theme.text(11)).foregroundStyle(.tertiary) }
                    Keycap(label: key)
                }
            }
            .frame(width: 120, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.text(13.5, .semibold))
                Text(detail).font(Theme.text(12.5)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 13)
    }

    private func stage(_ symbol: String, _ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(Theme.accent)
                .frame(height: 26)
            Text(title).font(Theme.text(13, .semibold))
            Text(detail)
                .font(Theme.text(11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func note(symbol: String, title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(.secondary)
            Text(title).font(Theme.text(14, .semibold))
            Text(text)
                .font(Theme.text(12.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.surface))
    }

    private func tip(_ question: String, _ answer: String) -> some View {
        (Text(question + " ").font(Theme.text(13.5, .semibold))
            + Text(answer).font(Theme.text(13.5)).foregroundColor(.secondary))
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Ajustes

/// Settings in the same cards as the rest of the app, with native controls
/// (segmented picker, switch, system buttons) tinted with the app colour.
struct SettingsView: View {
    @ObservedObject var controller: AppController
    @AppStorage(AppearanceMode.defaultsKey) private var appearance: AppearanceMode = .system
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var confirmDelete = false
    @State private var count = 0

    var body: some View {
        Page(title: "Ajustes") {
            group("General") {
                row("Apariencia", detail: "Sistema sigue el modo claro u oscuro de macOS.") {
                    Picker("Apariencia", selection: $appearance) {
                        ForEach(AppearanceMode.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .fixedSize()
                }
                divider
                row("Abrir al iniciar sesión", detail: "Dictado arranca discreto en la barra de menús.") {
                    Toggle("Abrir al iniciar sesión", isOn: $launchAtLogin)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
            }

            group("Permisos") {
                permission("Accesibilidad", detail: "Para escuchar el atajo ⌥ y pegar el texto.",
                           granted: controller.accessibilityGranted, open: Permissions.openAccessibilitySettings)
                divider
                permission("Micrófono", detail: "Para oír tu voz mientras dictas.",
                           granted: controller.microphoneGranted, open: Permissions.openMicrophoneSettings)
            }

            group("Transcripción") {
                value("Modelo", "Whisper large-v3 turbo · 632 MB")
                divider
                value("Dónde", "En este Mac, sin conexión")
                divider
                value("Estado", controller.statusMessage(for: controller.modelStatus) ?? "Listo")
            }

            group("Historial") {
                row(count == 1 ? "1 dictado guardado" : "\(count.formatted()) dictados guardados",
                    detail: "Se guardan solo en este Mac.") {
                    Button("Borrar historial…", role: .destructive) { confirmDelete = true }
                        .buttonStyle(.bordered)
                        .disabled(count == 0)
                }
            }
        }
        .onChange(of: appearance) { _, mode in mode.apply() }
        .onChange(of: launchAtLogin) { _, enabled in
            do {
                if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                launchAtLogin = SMAppService.mainApp.status == .enabled
            }
        }
        .onAppear(perform: refreshCount)
        .onChange(of: controller.historyVersion) { refreshCount() }
        .confirmationDialog("¿Borrar todo el historial?", isPresented: $confirmDelete) {
            Button(count == 1 ? "Borrar 1 dictado" : "Borrar \(count) dictados", role: .destructive) {
                controller.deleteAllHistory()
            }
        } message: {
            Text("Se borra de este Mac y no se puede deshacer.")
        }
    }

    private func refreshCount() { count = (try? controller.history?.count()) ?? 0 }

    private var divider: some View {
        Rectangle().fill(Theme.hairline).frame(height: 1).padding(.leading, 18)
    }

    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(Theme.text(13, .semibold))
                .foregroundStyle(.secondary)
                .padding(.leading, 4)
            VStack(spacing: 0) { content() }.card()
        }
    }

    private func row<Control: View>(_ title: String, detail: String,
                                    @ViewBuilder control: () -> Control) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.text(13.5, .medium))
                Text(detail).font(Theme.text(12)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 12)
            control()
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 13)
    }

    private func value(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(Theme.text(13.5, .medium))
            Spacer(minLength: 12)
            Text(value).font(Theme.text(13)).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 13)
    }

    private func permission(_ title: String, detail: String, granted: Bool,
                            open: @escaping () -> Void) -> some View {
        row(title, detail: detail) {
            if granted {
                Label("Activado", systemImage: "checkmark.circle.fill")
                    .font(Theme.text(13, .medium))
                    .foregroundStyle(.green)
            } else {
                Button("Activar…", action: open)
                    .buttonStyle(.borderedProminent)
            }
        }
    }
}

// MARK: - Acerca de

/// Classic Mac "About": icon, name, version, what it is and what it is built
/// with. The author is credited in one small line at the bottom.
struct AboutView: View {
    @Environment(\.openURL) private var openURL

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "0.1"
        return "Versión \(short)"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                AppIconView(size: 132)
                    .padding(.top, 36)
                Text("Dictado")
                    .font(Theme.display(52))
                    .padding(.top, 4)
                Text(version)
                    .font(Theme.text(12, .medium))
                    .foregroundStyle(.secondary)
                Text("Habla y el texto aparece donde tengas el cursor.\nLocal, privado y gratuito.")
                    .font(Theme.text(14))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 14)

                HStack(spacing: 10) {
                    Button("Cómo funciona") { MainWindowController.shared.select(.howTo) }
                    Button("Ajustes") { MainWindowController.shared.select(.settings) }
                }
                .controlSize(.large)
                .padding(.top, 22)

                VStack(spacing: 0) {
                    credit("WhisperKit", "Transcripción en el Neural Engine", "argmax · MIT")
                    Divider().padding(.leading, 16)
                    credit("Whisper large-v3 turbo", "El modelo de voz", "OpenAI · MIT")
                    Divider().padding(.leading, 16)
                    credit("Instrument Serif", "La tipografía de los títulos", "SIL OFL")
                }
                .card(radius: 12)
                .frame(maxWidth: 460)
                .padding(.top, 36)

                // The author: a discreet mention for whoever looks for it.
                Button { openURL(Author.url) } label: {
                    HStack(spacing: 6) {
                        if let logo = Author.logo {
                            Image(nsImage: logo)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 13, height: 10)
                        }
                        Text("Creado por \(Author.name) · arismultimedia.com")
                    }
                    .font(Theme.text(11))
                    .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .help("Abrir arismultimedia.com")
                .padding(.top, 28)
                .padding(.bottom, 32)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 36)
        }
    }

    private func credit(_ name: String, _ role: String, _ license: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(Theme.text(13, .medium))
                Text(role).font(Theme.text(11.5)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 12)
            Text(license).font(Theme.text(11.5)).foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}
