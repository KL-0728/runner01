//
//  ContentView.swift
//  runner01
//
//  Created by 11344113 on 5/4/26.
//

import SwiftUI

private struct Player: Identifiable {
    let id = UUID()
    var x: CGFloat = 60
    var y: CGFloat = 0
    var vy: CGFloat = 0
    var isOnGround: Bool = true
    let size: CGSize = CGSize(width: 28, height: 28)
}

private struct Obstacle: Identifiable {
    let id = UUID()
    var x: CGFloat
    var width: CGFloat
    var height: CGFloat
    var symbolName: String
    var color: Color
}

private enum GameState {
    case ready
    case running
    case gameOver
}

private struct GameConstants {
    static let gravity: CGFloat = -1400
    static let jumpVelocity: CGFloat = 520
    static let groundY: CGFloat = 80
    static let obstacleSpeed: CGFloat = 220
    static let spawnMinGap: CGFloat = 220
    static let spawnMaxGap: CGFloat = 360
    static let obstacleMinWidth: CGFloat = 24
    static let obstacleMaxWidth: CGFloat = 44
    static let obstacleMinHeight: CGFloat = 24
    static let obstacleMaxHeight: CGFloat = 60
}

struct ContentView: View {
    @State private var player = Player()
    @State private var obstacles: [Obstacle] = []
    @State private var state: GameState = .ready
    @State private var score: Int = 0
    @State private var lastSpawnX: CGFloat = 0
    @State private var worldOffset: CGFloat = 0
    @State private var lastUpdate: Date = .now

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Background
                LinearGradient(colors: [.blue.opacity(0.25), .mint.opacity(0.25)], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()

                // Ground
                VStack { Spacer(minLength: GameConstants.groundY) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .overlay(
                        Rectangle()
                            .fill(.green.opacity(0.4))
                            .frame(height: 6)
                            .offset(y: -GameConstants.groundY)
                    )

                // Obstacles
                ForEach(obstacles) { obs in
                    Image(systemName: obs.symbolName)
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(obs.color)
                        .frame(width: obs.width, height: obs.height)
                        .position(x: obs.x - worldOffset, y: geo.size.height - GameConstants.groundY - obs.height / 2)
                }

                // Player
                Text("🦖")
                    .font(.system(size: max(player.size.width, player.size.height)))
                    .position(x: player.x, y: geo.size.height - GameConstants.groundY - player.size.height / 2 - player.y)
                    .shadow(radius: 2, y: 1)

                // HUD
                VStack {
                    HStack {
                        Text("分數: \(score)")
                            .font(.headline)
                            .padding(8)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
                        Spacer()
                        stateBadge
                    }
                    .padding()
                    Spacer()

                    controls
                        .padding(.bottom, 24)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { handleJump() }
            .gesture(DragGesture(minimumDistance: 0).onEnded { _ in handleJump() })
            .overlay(gameOverOverlay)
            .onAppear {
                reset(availableWidth: geo.size.width)
            }
            .modifier(GameLoopModifier(state: $state) { dt in
                update(dt: dt, availableWidth: geo.size.width)
            })
        }
    }

    private var stateBadge: some View {
        Group {
            switch state {
            case .ready:
                Text("點擊開始")
            case .running:
                Text("奔跑中…")
            case .gameOver:
                Text("遊戲結束")
            }
        }
        .font(.subheadline.bold())
        .padding(8)
        .background(.ultraThinMaterial, in: Capsule())
    }

    private var controls: some View {
        HStack(spacing: 16) {
            Button(action: handleJump) {
                Label("跳躍", systemImage: "arrow.up")
                    .labelStyle(.titleAndIcon)
                    .padding(.horizontal, 16)
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.space, modifiers: [])

            Button(action: restart) {
                Label("重新開始", systemImage: "gobackward")
                    .labelStyle(.titleAndIcon)
                    .padding(.horizontal, 16)
            }
            .buttonStyle(.bordered)
            .keyboardShortcut("r")
        }
    }

    private var gameOverOverlay: some View {
        Group {
            if state == .gameOver {
                VStack(spacing: 12) {
                    Text("遊戲結束")
                        .font(.largeTitle.bold())
                    Text("分數: \(score)")
                        .font(.title3)
                    Button("再玩一次", action: restart)
                        .buttonStyle(.borderedProminent)
                }
                .padding(24)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
            }
        }
        .animation(.spring(), value: state)
    }

    private func restart() {
        state = .ready
        reset(availableWidth: UIScreen.main.bounds.width)
    }

    private func reset(availableWidth: CGFloat) {
        player = Player()
        obstacles = []
        score = 0
        lastSpawnX = 0
        worldOffset = 0
        lastUpdate = .now
        spawnIfNeeded(availableWidth: availableWidth)
    }

    private func handleJump() {
        guard state != .gameOver else { return }
        if state == .ready {
            state = .running
            return
        }
        if player.isOnGround {
            player.vy = GameConstants.jumpVelocity
            player.isOnGround = false
        }
    }

    private func update(dt: CGFloat, availableWidth: CGFloat) {
        guard state == .running else { return }

        // Physics
        player.vy += GameConstants.gravity * dt
        player.y += player.vy * dt
        if player.y <= 0 { // hit ground
            player.y = 0
            player.vy = 0
            player.isOnGround = true
        }

        // Move world
        worldOffset += GameConstants.obstacleSpeed * dt

        // Remove passed obstacles and increase score
        let oldCount = obstacles.count
        obstacles.removeAll { obs in (obs.x + obs.width) < worldOffset - 10 }
        let removed = oldCount - obstacles.count
        if removed > 0 { score += removed }

        // Spawn new obstacles ahead
        spawnIfNeeded(availableWidth: availableWidth)

        // Collision detection (AABB) with ground-relative coordinate system
        let playerRect = CGRect(
            x: player.x - player.size.width / 2,
            y: player.y,
            width: player.size.width,
            height: player.size.height
        )
        for obs in obstacles {
            let obsRect = CGRect(
                x: (obs.x - worldOffset) - obs.width / 2,
                y: 0,
                width: obs.width,
                height: obs.height
            )
            let forgivingPlayer = playerRect.insetBy(dx: 2, dy: 2)
            let forgivingObs = obsRect.insetBy(dx: 1, dy: 1)
            if forgivingPlayer.intersects(forgivingObs) {
                state = .gameOver
                break
            }
        }
    }

    private func spawnIfNeeded(availableWidth: CGFloat) {
        let screenRight = worldOffset + max(availableWidth, 360)
        while lastSpawnX < screenRight {
            let gap = CGFloat.random(in: GameConstants.spawnMinGap...GameConstants.spawnMaxGap)
            lastSpawnX += gap
            let w = CGFloat.random(in: GameConstants.obstacleMinWidth...GameConstants.obstacleMaxWidth)
            let h = CGFloat.random(in: GameConstants.obstacleMinHeight...GameConstants.obstacleMaxHeight)
            let symbols = ["shippingbox", "trash", "cone", "bag", "chair.lounge"]
            let colors: [Color] = [.orange, .brown, .gray, .purple, .blue]
            let symbol = symbols.randomElement() ?? "shippingbox"
            let color = colors.randomElement() ?? .orange
            obstacles.append(Obstacle(x: lastSpawnX, width: w, height: h, symbolName: symbol, color: color))
            lastSpawnX += w
        }
    }
}

private struct GameLoopModifier: ViewModifier {
    @Binding var state: GameState
    let onTick: (CGFloat) -> Void
    @State private var last: Date = .now

    func body(content: Content) -> some View {
        content
            .onAppear { last = .now }
            .overlay(
                TimelineView(.animation) { timeline in
                    Color.clear
                        .task(id: timeline.date) {
                            let now = timeline.date
                            let dt = max(0, now.timeIntervalSince(last))
                            last = now
                            if state == .running { onTick(CGFloat(dt)) }
                        }
                }
            )
    }
}

#Preview {
    ContentView()
}
