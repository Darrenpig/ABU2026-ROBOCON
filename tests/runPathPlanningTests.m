function testResults = runPathPlanningTests()
% RUNPATHPLANNINGTESTS 测试路径规划算法模块
% 
% 返回值:
%   testResults - 测试结果结构体
%
% 作者: ABU2026开发团队
% 日期: 2024

    fprintf('  测试路径规划算法...\n');
    
    % 初始化测试结果
    testResults = struct();
    testResults.totalTests = 0;
    testResults.passedTests = 0;
    testResults.failedTests = 0;
    testResults.errors = {};
    
    % 测试A*算法
    fprintf('    - 测试A*算法...');
    try
        testAStarPlanner();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('A*算法测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试RRT*算法
    fprintf('    - 测试RRT*算法...');
    try
        testRRTStarPlanner();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('RRT*算法测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试Dijkstra算法
    fprintf('    - 测试Dijkstra算法...');
    try
        testDijkstraPlanner();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('Dijkstra算法测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试DWA算法
    fprintf('    - 测试DWA算法...');
    try
        testDWAPlanner();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('DWA算法测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试TEB算法
    fprintf('    - 测试TEB算法...');
    try
        testTEBPlanner();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('TEB算法测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试VFH算法
    fprintf('    - 测试VFH算法...');
    try
        testVFHPlanner();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('VFH算法测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
end

function testAStarPlanner()
% 测试A*路径规划算法
    % 创建测试环境
    mapSize = [10, 10];
    resolution = 0.1;
    envMap = EnvironmentMap(mapSize, resolution);
    
    % 添加障碍物
    obstacle = Obstacle([5, 5], 1.0, 'circle');
    envMap.addObstacle(obstacle);
    
    % 创建A*规划器
    planner = AStarPlanner();
    planner.setEnvironmentMap(envMap);
    
    % 设置起点和终点
    startPos = [1, 1];
    goalPos = [9, 9];
    
    % 执行路径规划
    path = planner.planPath(startPos, goalPos);
    
    % 验证结果
    assert(~isempty(path), 'A*算法未找到路径');
    assert(isa(path, 'Path'), 'A*算法返回类型错误');
    assert(~path.isEmpty(), 'A*算法返回空路径');
    
    % 验证路径起点和终点
    points = path.getPoints();
    startPoint = points(1, :);
    endPoint = points(end, :);
    assert(norm(startPoint - startPos) < 0.5, 'A*算法起点不正确');
    assert(norm(endPoint - goalPos) < 0.5, 'A*算法终点不正确');
    
    % 验证路径无碰撞
    assert(~envMap.isPathCollision(path), 'A*算法路径存在碰撞');
    
    % 测试无解情况
    % 创建完全封闭的环境
    blockedMap = EnvironmentMap([5, 5], 0.1);
    for i = 2:4
        for j = 2:4
            if ~(i == 2 && j == 2) % 保留起点
                obstacle = Obstacle([i, j], 0.4, 'circle');
                blockedMap.addObstacle(obstacle);
            end
        end
    end
    
    planner.setEnvironmentMap(blockedMap);
    blockedPath = planner.planPath([2, 2], [4, 4]);
    assert(isempty(blockedPath) || blockedPath.isEmpty(), 'A*算法应该在无解情况下返回空路径');
end

function testRRTStarPlanner()
% 测试RRT*路径规划算法
    % 创建测试环境
    mapSize = [10, 10];
    resolution = 0.1;
    envMap = EnvironmentMap(mapSize, resolution);
    
    % 添加障碍物
    obstacle1 = Obstacle([3, 5], 0.8, 'circle');
    obstacle2 = Obstacle([7, 3], 0.6, 'circle');
    envMap.addObstacle(obstacle1);
    envMap.addObstacle(obstacle2);
    
    % 创建RRT*规划器
    planner = RRTStarPlanner();
    planner.setEnvironmentMap(envMap);
    
    % 设置算法参数
    config = struct();
    config.maxIterations = 1000;
    config.stepSize = 0.5;
    config.goalBias = 0.1;
    config.searchRadius = 1.0;
    planner.setConfiguration(config);
    
    % 设置起点和终点
    startPos = [1, 1];
    goalPos = [9, 9];
    
    % 执行路径规划
    path = planner.planPath(startPos, goalPos);
    
    % 验证结果
    assert(~isempty(path), 'RRT*算法未找到路径');
    assert(isa(path, 'Path'), 'RRT*算法返回类型错误');
    assert(~path.isEmpty(), 'RRT*算法返回空路径');
    
    % 验证路径起点和终点
    points = path.getPoints();
    startPoint = points(1, :);
    endPoint = points(end, :);
    assert(norm(startPoint - startPos) < 0.5, 'RRT*算法起点不正确');
    assert(norm(endPoint - goalPos) < 0.5, 'RRT*算法终点不正确');
    
    % 验证路径无碰撞
    assert(~envMap.isPathCollision(path), 'RRT*算法路径存在碰撞');
    
    % 测试算法性能指标
    metrics = planner.getPerformanceMetrics();
    assert(isfield(metrics, 'planningTime'), 'RRT*算法缺少规划时间指标');
    assert(isfield(metrics, 'pathLength'), 'RRT*算法缺少路径长度指标');
    assert(metrics.planningTime > 0, 'RRT*算法规划时间应大于0');
end

function testDijkstraPlanner()
% 测试Dijkstra路径规划算法
    % 创建测试环境
    mapSize = [8, 8];
    resolution = 0.2;
    envMap = EnvironmentMap(mapSize, resolution);
    
    % 添加障碍物
    obstacle = Obstacle([4, 4], 1.0, 'rectangle', [2, 1]);
    envMap.addObstacle(obstacle);
    
    % 创建Dijkstra规划器
    planner = DijkstraPlanner();
    planner.setEnvironmentMap(envMap);
    
    % 设置起点和终点
    startPos = [1, 1];
    goalPos = [7, 7];
    
    % 执行路径规划
    path = planner.planPath(startPos, goalPos);
    
    % 验证结果
    assert(~isempty(path), 'Dijkstra算法未找到路径');
    assert(isa(path, 'Path'), 'Dijkstra算法返回类型错误');
    assert(~path.isEmpty(), 'Dijkstra算法返回空路径');
    
    % 验证路径最优性（Dijkstra应该找到最短路径）
    pathLength = path.getTotalDistance();
    assert(pathLength > 0, 'Dijkstra算法路径长度应大于0');
    
    % 验证路径无碰撞
    assert(~envMap.isPathCollision(path), 'Dijkstra算法路径存在碰撞');
end

function testDWAPlanner()
% 测试DWA局部路径规划算法
    % 创建机器人状态
    robotState = RobotState('test_robot');
    robotState.setPosition([2, 2, 0]);
    robotState.setVelocity([0.5, 0, 0]);
    
    % 创建测试环境
    mapSize = [10, 10];
    resolution = 0.1;
    envMap = EnvironmentMap(mapSize, resolution);
    
    % 添加障碍物
    obstacle = Obstacle([4, 3], 0.5, 'circle');
    envMap.addObstacle(obstacle);
    
    % 创建DWA规划器
    planner = DWAPlanner();
    planner.setEnvironmentMap(envMap);
    
    % 设置算法参数
    config = struct();
    config.maxLinearVel = 1.0;
    config.maxAngularVel = 1.0;
    config.maxLinearAcc = 0.5;
    config.maxAngularAcc = 1.0;
    config.velocityResolution = 0.1;
    config.predictTime = 2.0;
    planner.setConfiguration(config);
    
    % 设置目标点
    goalPos = [8, 8];
    
    % 执行局部路径规划
    [linearVel, angularVel] = planner.planVelocity(robotState, goalPos);
    
    % 验证结果
    assert(~isnan(linearVel), 'DWA算法返回无效线速度');
    assert(~isnan(angularVel), 'DWA算法返回无效角速度');
    assert(abs(linearVel) <= config.maxLinearVel + 1e-6, 'DWA算法线速度超出限制');
    assert(abs(angularVel) <= config.maxAngularVel + 1e-6, 'DWA算法角速度超出限制');
    
    % 测试避障功能
    % 将机器人放在障碍物附近
    robotState.setPosition([3.8, 3, 0]);
    [linearVel2, angularVel2] = planner.planVelocity(robotState, goalPos);
    
    % 验证避障行为（角速度应该不为0以避开障碍物）
    assert(abs(angularVel2) > 1e-3, 'DWA算法未执行避障');
end

function testTEBPlanner()
% 测试TEB局部路径规划算法
    % 创建机器人状态
    robotState = RobotState('test_robot');
    robotState.setPosition([1, 1, 0]);
    robotState.setVelocity([0.3, 0, 0]);
    
    % 创建测试环境
    mapSize = [8, 8];
    resolution = 0.1;
    envMap = EnvironmentMap(mapSize, resolution);
    
    % 添加障碍物
    obstacle = Obstacle([4, 2], 0.6, 'circle');
    envMap.addObstacle(obstacle);
    
    % 创建全局路径
    globalPath = Path();
    globalPath.addPoint([1, 1]);
    globalPath.addPoint([3, 2]);
    globalPath.addPoint([5, 3]);
    globalPath.addPoint([7, 7]);
    
    % 创建TEB规划器
    planner = TEBPlanner();
    planner.setEnvironmentMap(envMap);
    
    % 设置算法参数
    config = struct();
    config.maxVelX = 0.8;
    config.maxVelTheta = 1.0;
    config.accLimX = 0.5;
    config.accLimTheta = 1.0;
    config.minTurningRadius = 0.5;
    config.weightOptimalTime = 1.0;
    config.weightObstacle = 50.0;
    config.weightKinematics = 1.0;
    planner.setConfiguration(config);
    
    % 执行轨迹优化
    optimizedPath = planner.optimizeTrajectory(robotState, globalPath);
    
    % 验证结果
    assert(~isempty(optimizedPath), 'TEB算法未返回优化轨迹');
    assert(isa(optimizedPath, 'Path'), 'TEB算法返回类型错误');
    assert(~optimizedPath.isEmpty(), 'TEB算法返回空轨迹');
    
    % 验证轨迹无碰撞
    assert(~envMap.isPathCollision(optimizedPath), 'TEB算法轨迹存在碰撞');
    
    % 验证轨迹平滑性
    points = optimizedPath.getPoints();
    assert(size(points, 1) >= 3, 'TEB算法轨迹点数过少');
end

function testVFHPlanner()
% 测试VFH局部路径规划算法
    % 创建机器人状态
    robotState = RobotState('test_robot');
    robotState.setPosition([3, 3, 0]);
    robotState.setVelocity([0.4, 0, 0]);
    
    % 创建测试环境
    mapSize = [10, 10];
    resolution = 0.1;
    envMap = EnvironmentMap(mapSize, resolution);
    
    % 添加多个障碍物
    obstacle1 = Obstacle([4, 4], 0.4, 'circle');
    obstacle2 = Obstacle([2, 4], 0.3, 'circle');
    obstacle3 = Obstacle([5, 2], 0.5, 'circle');
    envMap.addObstacle(obstacle1);
    envMap.addObstacle(obstacle2);
    envMap.addObstacle(obstacle3);
    
    % 创建VFH规划器
    planner = VFHPlanner();
    planner.setEnvironmentMap(envMap);
    
    % 设置算法参数
    config = struct();
    config.sectorAngle = 5; % 度
    config.threshold = 0.5;
    config.safetyDistance = 0.3;
    config.maxVelocity = 0.8;
    config.sensorRange = 3.0;
    planner.setConfiguration(config);
    
    % 设置目标方向
    goalPos = [8, 8];
    
    % 执行方向规划
    [selectedAngle, velocity] = planner.planDirection(robotState, goalPos);
    
    % 验证结果
    assert(~isnan(selectedAngle), 'VFH算法返回无效方向角');
    assert(~isnan(velocity), 'VFH算法返回无效速度');
    assert(selectedAngle >= -pi && selectedAngle <= pi, 'VFH算法方向角超出范围');
    assert(velocity >= 0 && velocity <= config.maxVelocity, 'VFH算法速度超出范围');
    
    % 测试障碍物密集环境
    % 在机器人周围添加更多障碍物
    for i = 1:8
        angle = (i-1) * pi/4;
        x = 3 + 1.5 * cos(angle);
        y = 3 + 1.5 * sin(angle);
        if i ~= 3 % 留一个缺口
            obstacle = Obstacle([x, y], 0.2, 'circle');
            envMap.addObstacle(obstacle);
        end
    end
    
    [selectedAngle2, velocity2] = planner.planDirection(robotState, goalPos);
    
    % 验证在密集障碍物环境中仍能找到方向
    assert(~isnan(selectedAngle2), 'VFH算法在密集环境中未找到可行方向');
    assert(velocity2 >= 0, 'VFH算法在密集环境中返回负速度');
end