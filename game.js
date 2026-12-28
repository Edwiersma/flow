// Multi Pong Game Logic

// Constants
const CANVAS_WIDTH = 800;
const CANVAS_HEIGHT = 600;
const PADDLE_WIDTH = 20;
const BALL_SIZE = 15;
const TRUNCATION_PERCENT = 0.10; // 10% truncation

// Input state tracking
const keyState = {};
const lastKeyState = {};

// Game state
const gameState = {
    status: 'menu', // menu, controls, ready, countdown, playing, gameover
    numPlayers: 2,
    numAI: 2,
    difficulty: 'medium',
    startingSpeed: 5,
    paddleSize: 3,
    maxScore: 9,
    arenaType: '2p', // 2p, 3p, 4p
    players: [],
    ball: null,
    scores: [],
    paddlePositions: [],
    paddleSpeed: 8,
    ballSpeed: 5,
    pongsCount: 0,
    countdown: 3,
    countdownTimer: null,
    lastTime: 0
};

// Player control mappings based on arena type
const controlMappings = {
    '2p': [
        { player: 'Left', controls: ['KeyQ', 'KeyA'] },
        { player: 'Right', controls: ['ArrowUp', 'ArrowDown'] }
    ],
    '3p': [
        { player: 'Left', controls: ['KeyQ', 'KeyA'] },
        { player: 'Right', controls: ['ArrowUp', 'ArrowDown'] },
        { player: 'Middle', controls: ['Comma', 'Period'] }
    ],
    '4p': [
        { player: 'Left', controls: ['KeyQ', 'KeyA'] },
        { player: 'Right', controls: ['Numpad8', 'Numpad2'] },
        { player: 'Top', controls: ['Comma', 'Period'] },
        { player: 'Bottom', controls: ['ArrowLeft', 'ArrowRight'] }
    ]
};

// DOM Elements
const canvas = document.getElementById('gameCanvas');
const ctx = canvas.getContext('2d');
const menu = document.getElementById('menu');
const controlsDisplay = document.getElementById('controls-display');
const readyCheck = document.getElementById('ready-check');
const countdownOverlay = document.getElementById('countdown');
const gameOverOverlay = document.getElementById('game-over');
const controlsList = document.getElementById('controls-list');
const readyList = document.getElementById('ready-list');
const winnerText = document.getElementById('winner-text');

// Initialize game
function initGame() {
    // Setup input listeners
    document.addEventListener('keydown', handleKeyDown);
    document.addEventListener('keyup', handleKeyUp);
    
    // Setup menu options
    setupMenuOptions();
    
    // Start game loop
    requestAnimationFrame(gameLoop);
}

// Menu option state
let selectedMenuIndex = 0;
const menuOptions = [
    { key: 'players', value: 2, min: 0, max: 4, step: 1 },
    { key: 'ai', value: 2, min: 0, max: 4, step: 1 },
    { key: 'difficulty', value: 'medium', options: ['easy', 'medium', 'hard'] },
    { key: 'speed', value: 5, min: 1, max: 20, step: 1 },
    { key: 'paddlesize', value: 3, min: 1, max: 5, step: 1 },
    { key: 'maxscore', value: 9, min: 1, max: 21, step: 1 }
];

// Setup menu options UI
function setupMenuOptions() {
    updateMenuUI();
    
    // Highlight current selection
    updateMenuSelection();
}

// Update menu option values in UI
function updateMenuUI() {
    menuOptions.forEach((opt, index) => {
        const valueId = `val-${opt.key}`;
        const element = document.getElementById(valueId);
        if (element) {
            if (opt.options) {
                element.textContent = opt.value.charAt(0).toUpperCase() + opt.value.slice(1);
            } else {
                element.textContent = opt.value;
            }
        }
    });
}

// Update menu selection highlighting
function updateMenuSelection() {
    const options = document.querySelectorAll('.menu-option');
    options.forEach((opt, index) => {
        if (index === selectedMenuIndex) {
            opt.classList.add('selected');
        } else {
            opt.classList.remove('selected');
        }
    });
}

// Handle menu navigation
function handleMenuNavigation() {
    const totalOptions = menuOptions.length;
    
    if (lastKeyState['ArrowUp'] && !keyState['ArrowUp']) {
        selectedMenuIndex = (selectedMenuIndex - 1 + totalOptions) % totalOptions;
    }
    
    if (lastKeyState['ArrowDown'] && !keyState['ArrowDown']) {
        selectedMenuIndex = (selectedMenuIndex + 1) % totalOptions;
    }
    
    // Left/Right only for menu index 0-5 (settings), not for start button
    if (selectedMenuIndex < 6) {
        const opt = menuOptions[selectedMenuIndex];
        
        if (lastKeyState['ArrowLeft'] && !keyState['ArrowLeft']) {
            if (opt.options) {
                const currentIndex = opt.options.indexOf(opt.value);
                opt.value = opt.options[(currentIndex - 1 + opt.options.length) % opt.options.length];
            } else {
                opt.value = Math.max(opt.min, opt.value - opt.step);
            }
            updateMenuUI();
        }
        
        if (lastKeyState['ArrowRight'] && !keyState['ArrowRight']) {
            if (opt.options) {
                const currentIndex = opt.options.indexOf(opt.value);
                opt.value = opt.options[(currentIndex + 1) % opt.options.length];
            } else {
                opt.value = Math.min(opt.max, opt.value + opt.step);
            }
            updateMenuUI();
        }
    }
}

// Handle menu selection
function handleMenuSelection() {
    const opt = menuOptions[selectedMenuIndex];
    
    if (selectedMenuIndex === 6) { // Start button
        startGame();
    }
}

// Handle key presses
function handleKeyDown(e) {
    keyState[e.code] = true;
    
    if (gameState.status === 'menu') {
        handleMenuNavigation();
    }
    
    if (gameState.status === 'controls') {
        checkPlayerReady(e.code);
    }
    
    if (gameState.status === 'ready') {
        checkPlayerReady(e.code);
    }
}

function handleKeyUp(e) {
    keyState[e.code] = false;
}

// Check if player pressed their assigned control
function checkPlayerReady(keyCode) {
    gameState.players.forEach((player, index) => {
        if (player.type === 'player' && !player.ready) {
            if (player.controls.includes(keyCode)) {
                player.ready = true;
                updateReadyList();
            }
        }
    });
    
    // Check if all players are ready
    if (gameState.players.every(p => p.type !== 'player' || p.ready)) {
        startCountdown();
    }
}

// Update ready list display
function updateReadyList() {
    readyList.innerHTML = '';
    gameState.players.forEach((player, index) => {
        const div = document.createElement('div');
        div.className = 'menu-option';
        if (player.ready) {
            div.innerHTML = `Player ${index + 1}: <span class="player-ready">READY</span>`;
        } else if (player.type === 'player') {
            div.innerHTML = `Player ${index + 1}: Press any control`;
        }
        readyList.appendChild(div);
    });
}

// Select a menu option (for mouse clicks)
function selectOption(optionKey) {
    const index = menuOptions.findIndex(opt => opt.key === optionKey);
    if (index !== -1) {
        selectedMenuIndex = index;
        updateMenuSelection();
    }
}

// Start the game
function startGame() {
    // Validate settings
    if (gameState.numPlayers + gameState.numAI > 4) {
        gameState.numAI = 4 - gameState.numPlayers;
        updateMenuUI();
    }
    
    // Calculate truncation
    const truncation = Math.floor(100 * TRUNCATION_PERCENT);
    
    // Determine arena type
    if (gameState.numPlayers + gameState.numAI === 2) {
        gameState.arenaType = '2p';
    } else if (gameState.numPlayers + gameState.numAI === 3) {
        gameState.arenaType = '3p';
    } else {
        gameState.arenaType = '4p';
    }
    
    // Initialize players
    gameState.players = [];
    const controls = controlMappings[gameState.arenaType];
    
    for (let i = 0; i < gameState.numPlayers; i++) {
        gameState.players.push({
            id: i,
            type: 'player',
            controls: controls[i] ? controls[i].controls : [],
            ready: false,
            score: 0
        });
    }
    
    for (let i = 0; i < gameState.numAI; i++) {
        gameState.players.push({
            id: gameState.numPlayers + i,
            type: 'ai',
            difficulty: gameState.difficulty,
            ready: true,
            score: 0
        });
    }
    
    // Initialize paddle positions
    gameState.paddlePositions = [];
    gameState.paddlePositions[0] = CANVAS_HEIGHT / 2; // Left paddle
    gameState.paddlePositions[1] = CANVAS_HEIGHT / 2; // Right paddle
    if (gameState.arenaType === '3p' || gameState.arenaType === '4p') {
        gameState.paddlePositions[2] = CANVAS_WIDTH / 2; // Middle/Top paddle
    }
    if (gameState.arenaType === '4p') {
        gameState.paddlePositions[3] = CANVAS_WIDTH / 2; // Bottom paddle
    }
    
    // Initialize ball
    gameState.ball = {
        x: CANVAS_WIDTH / 2,
        y: CANVAS_HEIGHT / 2,
        vx: gameState.ballSpeed,
        vy: gameState.ballSpeed,
        size: BALL_SIZE,
        speed: gameState.startingSpeed
    };
    
    // Initialize scores
    gameState.scores = gameState.players.map(() => 0);
    gameState.pongsCount = 0;
    
    // Update controls display
    updateControlsDisplay();
    
    // Switch to controls display
    menu.classList.add('hidden');
    controlsDisplay.classList.remove('hidden');
    gameState.status = 'controls';
}

// Update controls display
function updateControlsDisplay() {
    controlsList.innerHTML = '';
    gameState.players.forEach((player, index) => {
        const div = document.createElement('div');
        div.className = 'player-controls';
        const playerName = player.type === 'player' ? `Player ${index + 1}` : `AI ${index - gameState.numPlayers + 1}`;
        const controlsText = player.controls.join(', ');
        div.innerHTML = `<strong>${playerName}:</strong> ${controlsText}`;
        controlsList.appendChild(div);
    });
}

// Start countdown
function startCountdown() {
    controlsDisplay.classList.add('hidden');
    readyCheck.classList.add('hidden');
    countdownOverlay.classList.remove('hidden');
    
    gameState.countdown = 3;
    document.getElementById('countdown-value').textContent = gameState.countdown;
    
    gameState.countdownTimer = setInterval(() => {
        gameState.countdown--;
        document.getElementById('countdown-value').textContent = gameState.countdown;
        
        if (gameState.countdown <= 0) {
            clearInterval(gameState.countdownTimer);
            countdownOverlay.classList.add('hidden');
            gameState.status = 'playing';
        }
    }, 1000);
}

// Return to menu
function returnToMenu() {
    gameOverOverlay.classList.add('hidden');
    menu.classList.remove('hidden');
    gameState.status = 'menu';
    
    // Reset ball speed
    gameState.ballSpeed = 5;
}

// Game loop
function gameLoop(timestamp) {
    const deltaTime = timestamp - gameState.lastTime;
    gameState.lastTime = timestamp;
    
    update(deltaTime);
    render();
    
    requestAnimationFrame(gameLoop);
}

// Update game state
function update(deltaTime) {
    if (gameState.status === 'menu') {
        handleMenuNavigation();
    }
    
    if (gameState.status === 'playing') {
        updatePlayers();
        updateAI();
        updateBall();
        checkWinCondition();
    }
}

// Update player positions
function updatePlayers() {
    const speed = gameState.paddleSpeed;
    
    gameState.players.forEach((player, index) => {
        if (player.type === 'player') {
            // Left paddle (index 0)
            if (index === 0) {
                if (keyState['KeyQ']) gameState.paddlePositions[0] -= speed;
                if (keyState['KeyA']) gameState.paddlePositions[0] += speed;
            }
            
            // Right paddle (index 1)
            if (index === 1) {
                if (keyState['ArrowUp']) gameState.paddlePositions[1] -= speed;
                if (keyState['ArrowDown']) gameState.paddlePositions[1] += speed;
            }
            
            // Middle/Top paddle (index 2) - for 3p and 4p
            if (index === 2) {
                if (keyState['Comma']) gameState.paddlePositions[2] -= speed;
                if (keyState['Period']) gameState.paddlePositions[2] += speed;
            }
            
            // Bottom paddle (index 3) - for 4p
            if (index === 3) {
                if (keyState['ArrowLeft']) gameState.paddlePositions[3] -= speed;
                if (keyState['ArrowRight']) gameState.paddlePositions[3] += speed;
            }
        }
    });
    
    // Clamp paddle positions
    clampPaddlePositions();
}

// Clamp paddle positions to arena bounds
function clampPaddlePositions() {
    // Left and right paddles (y-axis movement)
    const paddleHalfSize = (CANVAS_HEIGHT * 0.15 * gameState.paddleSize) / 2;
    
    gameState.paddlePositions[0] = Math.max(
        paddleHalfSize,
        Math.min(CANVAS_HEIGHT - paddleHalfSize, gameState.paddlePositions[0])
    );
    
    gameState.paddlePositions[1] = Math.max(
        paddleHalfSize,
        Math.min(CANVAS_HEIGHT - paddleHalfSize, gameState.paddlePositions[1])
    );
    
    // Top and bottom paddles (x-axis movement)
    if (gameState.arenaType === '3p' || gameState.arenaType === '4p') {
        const truncation = CANVAS_WIDTH * TRUNCATION_PERCENT;
        const paddleHalfSizeX = (CANVAS_WIDTH * 0.15 * gameState.paddleSize) / 2;
        
        gameState.paddlePositions[2] = Math.max(
            truncation + paddleHalfSizeX,
            Math.min(CANVAS_WIDTH - truncation - paddleHalfSizeX, gameState.paddlePositions[2])
        );
    }
    
    if (gameState.arenaType === '4p') {
        const truncation = CANVAS_WIDTH * TRUNCATION_PERCENT;
        const paddleHalfSizeX = (CANVAS_WIDTH * 0.15 * gameState.paddleSize) / 2;
        
        gameState.paddlePositions[3] = Math.max(
            truncation + paddleHalfSizeX,
            Math.min(CANVAS_WIDTH - truncation - paddleHalfSizeX, gameState.paddlePositions[3])
        );
    }
}

// Update AI positions
function updateAI() {
    const paddleSize = CANVAS_HEIGHT * 0.15 * gameState.paddleSize;
    const paddleHalfSize = paddleSize / 2;
    const ball = gameState.ball;
    
    gameState.players.forEach((player, index) => {
        if (player.type === 'ai') {
            const difficulty = player.difficulty;
            let reactionSpeed;
            
            switch (difficulty) {
                case 'easy':
                    reactionSpeed = gameState.paddleSpeed * 0.5;
                    break;
                case 'hard':
                    reactionSpeed = gameState.paddleSpeed * 1.2;
                    break;
                default:
                    reactionSpeed = gameState.paddleSpeed * 0.8;
            }
            
            // AI paddle movement based on arena type
            if (index === 0) {
                // Left AI paddle - follow ball Y
                if (gameState.paddlePositions[0] < ball.y - paddleHalfSize) {
                    gameState.paddlePositions[0] += reactionSpeed;
                } else if (gameState.paddlePositions[0] > ball.y + paddleHalfSize) {
                    gameState.paddlePositions[0] -= reactionSpeed;
                }
            } else if (index === 1) {
                // Right AI paddle - follow ball Y
                if (gameState.paddlePositions[1] < ball.y - paddleHalfSize) {
                    gameState.paddlePositions[1] += reactionSpeed;
                } else if (gameState.paddlePositions[1] > ball.y + paddleHalfSize) {
                    gameState.paddlePositions[1] -= reactionSpeed;
                }
            } else if (index === 2) {
                // Middle/Top AI paddle - follow ball X
                if (gameState.paddlePositions[2] < ball.x - paddleHalfSize) {
                    gameState.paddlePositions[2] += reactionSpeed;
                } else if (gameState.paddlePositions[2] > ball.x + paddleHalfSize) {
                    gameState.paddlePositions[2] -= reactionSpeed;
                }
            } else if (index === 3) {
                // Bottom AI paddle - follow ball X
                if (gameState.paddlePositions[3] < ball.x - paddleHalfSize) {
                    gameState.paddlePositions[3] += reactionSpeed;
                } else if (gameState.paddlePositions[3] > ball.x + paddleHalfSize) {
                    gameState.paddlePositions[3] -= reactionSpeed;
                }
            }
        }
    });
    
    clampPaddlePositions();
}

// Update ball position and physics
function updateBall() {
    const ball = gameState.ball;
    const paddleSize = CANVAS_HEIGHT * 0.15 * gameState.paddleSize;
    const truncation = CANVAS_WIDTH * TRUNCATION_PERCENT;
    
    // Move ball
    ball.x += ball.vx;
    ball.y += ball.vy;
    
    let paddleHit = false;
    
    // Check paddle collisions
    if (gameState.arenaType === '2p') {
        // 2-player classic mode
        // Left paddle (x=50, y range from paddlePositions[0] - paddleSize/2 to + paddleSize/2)
        if (ball.x <= 50 + PADDLE_WIDTH && 
            ball.y >= gameState.paddlePositions[0] - paddleSize/2 &&
            ball.y <= gameState.paddlePositions[0] + paddleSize/2) {
            ball.vx = Math.abs(ball.vx) * 1.05; // Speed up slightly on hit
            ball.x = 50 + PADDLE_WIDTH + 1;
            paddleHit = true;
        }
        
        // Right paddle (x=750, y range)
        if (ball.x >= CANVAS_WIDTH - 50 - PADDLE_WIDTH && 
            ball.y >= gameState.paddlePositions[1] - paddleSize/2 &&
            ball.y <= gameState.paddlePositions[1] + paddleSize/2) {
            ball.vx = -Math.abs(ball.vx) * 1.05;
            ball.x = CANVAS_WIDTH - 50 - PADDLE_WIDTH - 1;
            paddleHit = true;
        }
        
        // Top and bottom walls
        if (ball.y <= 0 || ball.y >= CANVAS_HEIGHT) {
            ball.vy = -ball.vy;
        }
    } else if (gameState.arenaType === '3p') {
        // 3-player arena (truncated triangle)
        // Truncated corners at (100, 100), (700, 100), (400, 550)
        // Left paddle
        if (ball.x <= 100 + PADDLE_WIDTH && 
            ball.y >= gameState.paddlePositions[0] - paddleSize/2 &&
            ball.y <= gameState.paddlePositions[0] + paddleSize/2 &&
            ball.y >= 100 && ball.y <= CANVAS_HEIGHT - 100) {
            ball.vx = Math.abs(ball.vx) * 1.05;
            ball.x = 100 + PADDLE_WIDTH + 1;
            paddleHit = true;
        }
        
        // Right paddle
        if (ball.x >= CANVAS_WIDTH - 100 - PADDLE_WIDTH && 
            ball.y >= gameState.paddlePositions[1] - paddleSize/2 &&
            ball.y <= gameState.paddlePositions[1] + paddleSize/2 &&
            ball.y >= 100 && ball.y <= CANVAS_HEIGHT - 100) {
            ball.vx = -Math.abs(ball.vx) * 1.05;
            ball.x = CANVAS_WIDTH - 100 - PADDLE_WIDTH - 1;
            paddleHit = true;
        }
        
        // Middle paddle (bottom, x-axis movement)
        if (ball.y >= CANVAS_HEIGHT - 100 - PADDLE_WIDTH &&
            ball.x >= gameState.paddlePositions[2] - paddleSize/2 &&
            ball.x <= gameState.paddlePositions[2] + paddleSize/2) {
            ball.vy = -Math.abs(ball.vy) * 1.05;
            ball.y = CANVAS_HEIGHT - 100 - PADDLE_WIDTH - 1;
            paddleHit = true;
        }
        
        // Truncated corners - check if ball is in corner region
        if (isInTruncatedCorner(ball.x, ball.y, 100, 100)) {
            ball.vx = -ball.vx;
            ball.vy = -ball.vy;
        }
        if (isInTruncatedCorner(ball.x, ball.y, CANVAS_WIDTH - 100, 100)) {
            ball.vx = -ball.vx;
            ball.vy = -ball.vy;
        }
        if (isInTruncatedCorner(ball.x, ball.y, CANVAS_WIDTH / 2, CANVAS_HEIGHT - 100)) {
            ball.vx = -ball.vx;
            ball.vy = -ball.vy;
        }
    } else if (gameState.arenaType === '4p') {
        // 4-player arena (truncated square)
        // Truncated corners at (100, 100), (700, 100), (700, 500), (100, 500)
        
        // Left paddle (y-axis movement)
        if (ball.x <= 100 + PADDLE_WIDTH && 
            ball.y >= gameState.paddlePositions[0] - paddleSize/2 &&
            ball.y <= gameState.paddlePositions[0] + paddleSize/2 &&
            ball.y >= 100 && ball.y <= CANVAS_HEIGHT - 100) {
            ball.vx = Math.abs(ball.vx) * 1.05;
            ball.x = 100 + PADDLE_WIDTH + 1;
            paddleHit = true;
        }
        
        // Right paddle (y-axis movement)
        if (ball.x >= CANVAS_WIDTH - 100 - PADDLE_WIDTH && 
            ball.y >= gameState.paddlePositions[1] - paddleSize/2 &&
            ball.y <= gameState.paddlePositions[1] + paddleSize/2 &&
            ball.y >= 100 && ball.y <= CANVAS_HEIGHT - 100) {
            ball.vx = -Math.abs(ball.vx) * 1.05;
            ball.x = CANVAS_WIDTH - 100 - PADDLE_WIDTH - 1;
            paddleHit = true;
        }
        
        // Top paddle (x-axis movement)
        if (ball.y <= 100 + PADDLE_WIDTH &&
            ball.x >= gameState.paddlePositions[2] - paddleSize/2 &&
            ball.x <= gameState.paddlePositions[2] + paddleSize/2) {
            ball.vy = Math.abs(ball.vy) * 1.05;
            ball.y = 100 + PADDLE_WIDTH + 1;
            paddleHit = true;
        }
        
        // Bottom paddle (x-axis movement)
        if (ball.y >= CANVAS_HEIGHT - 100 - PADDLE_WIDTH &&
            ball.x >= gameState.paddlePositions[3] - paddleSize/2 &&
            ball.x <= gameState.paddlePositions[3] + paddleSize/2) {
            ball.vy = -Math.abs(ball.vy) * 1.05;
            ball.y = CANVAS_HEIGHT - 100 - PADDLE_WIDTH - 1;
            paddleHit = true;
        }
        
        // Truncated corners
        if (isInTruncatedCorner(ball.x, ball.y, 100, 100)) {
            ball.vx = -ball.vx;
            ball.vy = -ball.vy;
        }
        if (isInTruncatedCorner(ball.x, ball.y, CANVAS_WIDTH - 100, 100)) {
            ball.vx = -ball.vx;
            ball.vy = -ball.vy;
        }
        if (isInTruncatedCorner(ball.x, ball.y, CANVAS_WIDTH - 100, CANVAS_HEIGHT - 100)) {
            ball.vx = -ball.vx;
            ball.vy = -ball.vy;
        }
        if (isInTruncatedCorner(ball.x, ball.y, 100, CANVAS_HEIGHT - 100)) {
            ball.vx = -ball.vx;
            ball.vy = -ball.vy;
        }
    }
    
    // Check for paddle hit for speed increase
    if (paddleHit) {
        gameState.pongsCount++;
        if (gameState.pongsCount % 5 === 0) {
            // Increase ball speed
            ball.speed++;
            ball.vx = (ball.vx / Math.abs(ball.vx)) * ball.speed;
            ball.vy = (ball.vy / Math.abs(ball.vy)) * ball.speed;
        }
    }
    
    // Check for score (ball goes out of bounds)
    if (gameState.arenaType === '2p') {
        if (ball.x < 0) {
            // Right player scores
            gameState.scores[1]++;
            resetBall(1);
        } else if (ball.x > CANVAS_WIDTH) {
            // Left player scores
            gameState.scores[0]++;
            resetBall(-1);
        }
    } else if (gameState.arenaType === '3p') {
        // 3-player scoring
        if (ball.x < 0 || ball.y < 0) {
            // Right player scores (index 1)
            gameState.scores[1]++;
            resetBall(1);
        } else if (ball.y > CANVAS_HEIGHT) {
            // Middle player scores (index 2)
            gameState.scores[2]++;
            resetBall(1);
        }
    } else if (gameState.arenaType === '4p') {
        // 4-player scoring
        if (ball.x < 0) {
            // Right player scores (index 1)
            gameState.scores[1]++;
            resetBall(1);
        } else if (ball.x > CANVAS_WIDTH) {
            // Left player scores (index 0)
            gameState.scores[0]++;
            resetBall(-1);
        } else if (ball.y < 0) {
            // Bottom player scores (index 3)
            gameState.scores[3]++;
            resetBall(1);
        } else if (ball.y > CANVAS_HEIGHT) {
            // Top player scores (index 2)
            gameState.scores[2]++;
            resetBall(1);
        }
    }
}

// Check if point is in truncated corner region
function isInTruncatedCorner(x, y, cornerX, cornerY) {
    const truncation = CANVAS_WIDTH * TRUNCATION_PERCENT;
    if (cornerX < CANVAS_WIDTH / 2 && cornerY < CANVAS_HEIGHT / 2) {
        // Top-left corner
        return x < cornerX + truncation && y < cornerY + truncation;
    } else if (cornerX > CANVAS_WIDTH / 2 && cornerY < CANVAS_HEIGHT / 2) {
        // Top-right corner
        return x > cornerX - truncation && y < cornerY + truncation;
    } else if (cornerX > CANVAS_WIDTH / 2 && cornerY > CANVAS_HEIGHT / 2) {
        // Bottom-right corner
        return x > cornerX - truncation && y > cornerY - truncation;
    } else {
        // Bottom-left corner
        return x < cornerX + truncation && y > cornerY - truncation;
    }
}

// Reset ball position and direction
function resetBall(direction) {
    const ball = gameState.ball;
    ball.x = CANVAS_WIDTH / 2;
    ball.y = CANVAS_HEIGHT / 2;
    ball.speed = gameState.startingSpeed;
    ball.vx = direction * ball.speed;
    ball.vy = (Math.random() * 2 - 1) * ball.speed;
    gameState.pongsCount = 0;
}

// Check win condition
function checkWinCondition() {
    if (gameState.scores.some(score => score >= gameState.maxScore)) {
        const winnerIndex = gameState.scores.indexOf(gameState.maxScore);
        const winner = gameState.players[winnerIndex];
        
        gameOverOverlay.classList.remove('hidden');
        winnerText.textContent = winner.type === 'player' 
            ? `Player ${winnerIndex + 1} Wins!`
            : `AI ${winnerIndex - gameState.numPlayers + 1} Wins!`;
        gameState.status = 'gameover';
    }
}

// Render game
function render() {
    // Clear canvas
    ctx.fillStyle = '#000';
    ctx.fillRect(0, 0, CANVAS_WIDTH, CANVAS_HEIGHT);
    
    if (gameState.status === 'playing') {
        // Draw arena
        drawArena();
        
        // Draw paddles
        drawPaddles();
        
        // Draw ball
        drawBall();
        
        // Draw score in middle of arena
        drawScore();
    }
}

// Draw arena based on type
function drawArena() {
    ctx.strokeStyle = '#fff';
    ctx.lineWidth = 2;
    
    const truncation = CANVAS_WIDTH * TRUNCATION_PERCENT;
    
    if (gameState.arenaType === '2p') {
        // Classic rectangular arena
        ctx.strokeRect(0, 0, CANVAS_WIDTH, CANVAS_HEIGHT);
        
        // Center line
        ctx.beginPath();
        ctx.setLineDash([10, 10]);
        ctx.moveTo(CANVAS_WIDTH / 2, 0);
        ctx.lineTo(CANVAS_WIDTH / 2, CANVAS_HEIGHT);
        ctx.stroke();
        ctx.setLineDash([]);
    } else if (gameState.arenaType === '3p') {
        // Truncated triangle
        ctx.beginPath();
        ctx.moveTo(100, 100); // Top-left truncated corner
        ctx.lineTo(CANVAS_WIDTH - 100, 100); // Top-right truncated corner
        ctx.lineTo(CANVAS_WIDTH / 2, CANVAS_HEIGHT - 100); // Bottom
        ctx.closePath();
        ctx.stroke();
        
        // Draw truncated corners
        ctx.beginPath();
        ctx.moveTo(0, 100);
        ctx.lineTo(100, 100);
        ctx.lineTo(100, 0);
        ctx.stroke();
        
        ctx.beginPath();
        ctx.moveTo(CANVAS_WIDTH - 100, 0);
        ctx.lineTo(CANVAS_WIDTH - 100, 100);
        ctx.lineTo(CANVAS_WIDTH, 100);
        ctx.stroke();
    } else if (gameState.arenaType === '4p') {
        // Truncated square
        ctx.beginPath();
        ctx.moveTo(100, 100);
        ctx.lineTo(CANVAS_WIDTH - 100, 100);
        ctx.lineTo(CANVAS_WIDTH - 100, CANVAS_HEIGHT - 100);
        ctx.lineTo(100, CANVAS_HEIGHT - 100);
        ctx.closePath();
        ctx.stroke();
        
        // Center line
        ctx.beginPath();
        ctx.setLineDash([10, 10]);
        ctx.moveTo(CANVAS_WIDTH / 2, 100);
        ctx.lineTo(CANVAS_WIDTH / 2, CANVAS_HEIGHT - 100);
        ctx.moveTo(100, CANVAS_HEIGHT / 2);
        ctx.lineTo(CANVAS_WIDTH - 100, CANVAS_HEIGHT / 2);
        ctx.stroke();
        ctx.setLineDash([]);
    }
}

// Draw paddles
function drawPaddles() {
    const paddleSize = CANVAS_HEIGHT * 0.15 * gameState.paddleSize;
    
    // Left paddle (y-axis movement)
    ctx.fillStyle = '#fff';
    ctx.fillRect(50, gameState.paddlePositions[0] - paddleSize/2, PADDLE_WIDTH, paddleSize);
    
    // Right paddle (y-axis movement)
    ctx.fillRect(CANVAS_WIDTH - 50 - PADDLE_WIDTH, gameState.paddlePositions[1] - paddleSize/2, PADDLE_WIDTH, paddleSize);
    
    // Middle/Top paddle (x-axis movement) - for 3p and 4p
    if (gameState.arenaType === '3p' || gameState.arenaType === '4p') {
        const paddleSizeX = CANVAS_WIDTH * 0.15 * gameState.paddleSize;
        ctx.fillRect(gameState.paddlePositions[2] - paddleSizeX/2, CANVAS_HEIGHT - 100 - PADDLE_WIDTH, paddleSizeX, PADDLE_WIDTH);
    }
    
    // Bottom paddle (x-axis movement) - for 4p
    if (gameState.arenaType === '4p') {
        const paddleSizeX = CANVAS_WIDTH * 0.15 * gameState.paddleSize;
        ctx.fillRect(gameState.paddlePositions[3] - paddleSizeX/2, 100, paddleSizeX, PADDLE_WIDTH);
    }
}

// Draw ball
function drawBall() {
    const ball = gameState.ball;
    ctx.fillStyle = '#fff';
    ctx.fillRect(ball.x - ball.size/2, ball.y - ball.size/2, ball.size, ball.size);
}

// Draw score
function drawScore() {
    const totalPlayers = gameState.numPlayers + gameState.numAI;
    let scoreText = '';
    
    if (totalPlayers === 2) {
        scoreText = `${gameState.scores[0]}   ${gameState.scores[1]}`;
    } else {
        scoreText = gameState.scores.map(s => s).join('   ');
    }
    
    ctx.fillStyle = '#888';
    ctx.font = '48px "Courier New", monospace';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(scoreText, CANVAS_WIDTH / 2, CANVAS_HEIGHT / 2);
}

// Update key state for next frame
function updateKeyState() {
    for (const key in keyState) {
        lastKeyState[key] = keyState[key];
    }
}

// Run updateKeyState at the end of each frame
const originalUpdate = update;
update = function(deltaTime) {
    originalUpdate(deltaTime);
    updateKeyState();
};

// Start the game
initGame();
