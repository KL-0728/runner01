import SwiftUI

struct GameConstants {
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
    static let playerX: CGFloat = 60
    static let playerSize = CGSize(width: 28, height: 28)
}

enum GameState {
    case ready, running, gameOver
}

struct Obstacle: Identifiable {
    let id = UUID()
    let symbolName: String
    let color: Color
    let width: CGFloat
    let height: CGFloat
    var x: CGFloat
}

struct Player {
    var y: CGFloat = 0
    var vy: CGFloat = 0
    var size: CGSize = GameConstants.playerSize
    var isOnGround: Bool = true
    let x: CGFloat = GameConstants.playerX
}

struct ContentView: View {
    @State private var gameState: GameState = .ready
    @State private var player = Player()
    @State private var worldOffset: CGFloat = 0
    @State private var obstacles: [Obstacle] = []
    @State private var score: Int = 0
    
    // Next obstacle spawn X position (world coordinate)
    @State private var nextSpawnX: CGFloat = 0
    
    // Random obstacle appearance data
    private let obstacleSymbols = ["shippingbox", "trash", "cone", "bag", "chair.lounge"]
    private let obstacleColors: [Color] = [.orange, .brown, .gray, .purple, .blue]
    
    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Background gradient blue to green top-down
                LinearGradient(colors: [.blue.opacity(0.5), .green.opacity(0.5)], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                
                // Ground line
                Rectangle()
                    .fill(Color.brown)
                    .frame(height: 4)
                    .position(x: geo.size.width / 2, y: geo.size.height - GameConstants.groundY)
                
                // Player (dinosaur emoji)
                Text("🦖")
                    .font(.system(size: player.size.width))
                    .position(x: player.x, y: geo.size.height - GameConstants.groundY - player.y - player.size.height/2)
                
                // Obstacles
                ForEach(obstacles) { obs in
                    Image(systemName: obs.symbolName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: obs.width, height: obs.height)
                        .foregroundColor(obs.color)
                        .position(
                            x: obs.x - worldOffset,
                            y: geo.size.height - GameConstants.groundY - obs.height / 2
                        )
                }
                
                // HUD
                VStack {
                    HStack {
                        Text("Score: \(score)")
                            .font(.headline)
                            .padding()
                        Spacer()
                        // Status badge
                        Group {
                            switch gameState {
                            case .ready:
                                Text("Ready")
                                    .padding(6)
                                    .background(Color.yellow.opacity(0.8))
                                    .cornerRadius(6)
                            case .running:
                                Text("Running")
                                    .padding(6)
                                    .background(Color.green.opacity(0.8))
                                    .cornerRadius(6)
                            case .gameOver:
                                Text("Game Over")
                                    .padding(6)
                                    .background(Color.red.opacity(0.8))
                                    .cornerRadius(6)
                            }
                        }
                    }
                    Spacer()
                }
                
                // Ready overlay
                if gameState == .ready {
                    VStack {
                        Text("點擊開始")
                            .font(.largeTitle)
                            .bold()
                            .padding()
                            .background(Color.white.opacity(0.8))
                            .cornerRadius(10)
                    }
                }
                
                // Game Over overlay
                if gameState == .gameOver {
                    VStack(spacing: 20) {
                        Text("遊戲結束")
                            .font(.largeTitle)
                            .bold()
                        Text("分數：\(score)")
                            .font(.title2)
                        Button(action: restart) {
                            Text("再玩一次")
                                .font(.title3)
                                .foregroundColor(.white)
                                .padding()
                                .background(Color.blue)
                                .cornerRadius(8)
                        }
                    }
                    .padding()
                    .background(Color.white.opacity(0.9))
                    .cornerRadius(15)
                    .shadow(radius: 10)
                }
            }
            .contentShape(Rectangle()) // allow tap anywhere
            .onTapGesture {
                handleTap()
            }
            .gesture(DragGesture(minimumDistance: 0).onEnded { _ in
                handleTap()
            })
            .focusable(true)
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                // Focusable workaround on iOS if needed
            }
            .onAppear {
                reset()
                setupKeyboardShortcuts()
            }
            .background(
                TimelineView(.animation) { timeline in
                    Color.clear.onChange(of: timeline.date) { _ in
                        updateGame(dt: 1.0 / 60.0) // approx 60fps
                    }
                }
            )
        }
    }
    
    private func setupKeyboardShortcuts() {
        #if os(macOS) || targetEnvironment(macCatalyst)
        // Add keyboard shortcuts for macOS or Catalyst
        // Space: start or jump
        // R: restart
        #endif
    }
    
    private func handleTap() {
        switch gameState {
        case .ready:
            gameState = .running
        case .running:
            if player.isOnGround {
                player.vy = GameConstants.jumpVelocity
                player.isOnGround = false
            }
        case .gameOver:
            break
        }
    }
    
    private func updateGame(dt: Double) {
        guard gameState == .running else { return }
        
        let dtf = CGFloat(dt)
        
        // Update player physics
        player.vy += GameConstants.gravity * dtf
        player.y += player.vy * dtf
        
        if player.y <= 0 {
            player.y = 0
            player.vy = 0
            player.isOnGround = true
        }
        
        // Update world offset
        worldOffset += GameConstants.obstacleSpeed * dtf
        
        // Spawn obstacles if needed
        if obstacles.isEmpty {
            nextSpawnX = worldOffset + 300
        }
        
        while nextSpawnX < worldOffset + 800 {
            let width = CGFloat.random(in: GameConstants.obstacleMinWidth...GameConstants.obstacleMaxWidth)
            let height = CGFloat.random(in: GameConstants.obstacleMinHeight...GameConstants.obstacleMaxHeight)
            let symbol = obstacleSymbols.randomElement()!
            let color = obstacleColors.randomElement()!
            let obs = Obstacle(symbolName: symbol, color: color, width: width, height: height, x: nextSpawnX)
            obstacles.append(obs)
            nextSpawnX += CGFloat.random(in: GameConstants.spawnMinGap...GameConstants.spawnMaxGap)
        }
        
        // Remove obstacles left of screen and add score
        obstacles.removeAll { obs in
            let obsRight = obs.x - worldOffset + obs.width / 2
            if obsRight < 0 {
                score += 1
                return true
            }
            return false
        }
        
        // Collision detection
        let playerBox = CGRect(
            x: player.x - player.size.width / 2 + 2,
            y: player.y + 2,
            width: player.size.width - 4,
            height: player.size.height - 4
        )
        
        for obs in obstacles {
            let obsBox = CGRect(
                x: (obs.x - worldOffset) - obs.width / 2 + 1,
                y: 0 + 1,
                width: obs.width - 2,
                height: obs.height - 2
            )
            if playerBox.intersects(obsBox) {
                gameState = .gameOver
                break
            }
        }
    }
    
    private func reset() {
        player = Player()
        worldOffset = 0
        obstacles.removeAll()
        score = 0
        nextSpawnX = 0
    }
    
    private func restart() {
        reset()
        gameState = .ready
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
