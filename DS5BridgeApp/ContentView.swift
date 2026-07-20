import SwiftUI

struct ContentView: View {
    @StateObject private var controller = ControllerManager()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Circle()
                    .fill(controller.isConnected ? Color.cyan : Color.gray.opacity(0.4))
                    .frame(width: 10, height: 10)
                Text(controller.status)
                    .font(.system(.body, design: .monospaced))
                Spacer()
                if controller.isConnected {
                    Text("light bar → cyan")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding()

            Divider()

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 1) {
                        ForEach(Array(controller.inputLog.enumerated()), id: \.offset) { index, line in
                            Text(line)
                                .font(.system(.caption, design: .monospaced))
                                .id(index)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 6)
                }
                .onChange(of: controller.inputLog.count) { count in
                    if count > 0 {
                        withAnimation { proxy.scrollTo(count - 1, anchor: .bottom) }
                    }
                }
            }

            if !controller.isConnected {
                Spacer()
                Text("Plug in your DualSense via USB or pair via Bluetooth.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                Spacer()
            }
        }
    }
}
