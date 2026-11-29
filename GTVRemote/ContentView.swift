import SwiftUI

struct ContentView: View {
    @StateObject private var connection = TVConnection()
    @StateObject private var discovery = TVDiscovery()

    var body: some View {
        NavigationStack {
            Group {
                if connection.isConnected {
                    RemoteView(connection: connection)
                } else {
                    ConnectView(connection: connection, discovery: discovery)
                }
            }
            .navigationTitle("GTV Remote")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if connection.isConnected {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Disconnect", role: .destructive) {
                            connection.disconnect()
                        }
                    }
                }
            }
        }
        .onAppear {
            discovery.start()
            connection.connectToSavedHostIfAvailable()
        }
    }
}

#Preview {
    ContentView()
}
