function testResults = runCoreDataStructureTests()
% RUNCOREDATASTRUCTURETESTS 测试核心数据结构类
% 
% 返回值:
%   testResults - 测试结果结构体
%
% 作者: ABU2026开发团队
% 日期: 2024

    fprintf('  测试核心数据结构...\n');
    
    % 初始化测试结果
    testResults = struct();
    testResults.totalTests = 0;
    testResults.passedTests = 0;
    testResults.failedTests = 0;
    testResults.errors = {};
    
    % 测试RobotState类
    fprintf('    - 测试RobotState类...');
    try
        testRobotState();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('RobotState测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试Path类
    fprintf('    - 测试Path类...');
    try
        testPath();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('Path测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试EnvironmentMap类
    fprintf('    - 测试EnvironmentMap类...');
    try
        testEnvironmentMap();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('EnvironmentMap测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试Obstacle类
    fprintf('    - 测试Obstacle类...');
    try
        testObstacle();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('Obstacle测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
end

function testRobotState()
% 测试RobotState类的功能
    % 创建机器人状态对象
    robotState = RobotState('robot_1');
    
    % 测试基本属性设置
    assert(strcmp(robotState.id, 'robot_1'), 'ID设置失败');
    
    % 测试位置设置
    robotState.setPosition([1.0, 2.0, 0.5]);
    pos = robotState.getPosition();
    assert(abs(pos(1) - 1.0) < 1e-6, '位置X设置失败');
    assert(abs(pos(2) - 2.0) < 1e-6, '位置Y设置失败');
    assert(abs(pos(3) - 0.5) < 1e-6, '位置角度设置失败');
    
    % 测试速度设置
    robotState.setVelocity([0.5, 0.0, 0.1]);
    vel = robotState.getVelocity();
    assert(abs(vel(1) - 0.5) < 1e-6, '线速度设置失败');
    assert(abs(vel(2) - 0.0) < 1e-6, '侧向速度设置失败');
    assert(abs(vel(3) - 0.1) < 1e-6, '角速度设置失败');
    
    % 测试状态更新
    robotState.updateState([2.0, 3.0, 1.0], [0.3, 0.0, 0.05]);
    pos = robotState.getPosition();
    vel = robotState.getVelocity();
    assert(abs(pos(1) - 2.0) < 1e-6, '状态更新位置失败');
    assert(abs(vel(1) - 0.3) < 1e-6, '状态更新速度失败');
    
    % 测试有效性检查
    assert(robotState.isValid(), '状态有效性检查失败');
end

function testPath()
% 测试Path类的功能
    % 创建路径对象
    path = Path();
    
    % 测试空路径
    assert(path.isEmpty(), '空路径检查失败');
    assert(path.getLength() == 0, '空路径长度检查失败');
    
    % 添加路径点
    path.addPoint([0, 0]);
    path.addPoint([1, 1]);
    path.addPoint([2, 0]);
    
    % 测试路径长度
    assert(~path.isEmpty(), '非空路径检查失败');
    assert(path.getLength() == 3, '路径长度检查失败');
    
    % 测试路径点获取
    points = path.getPoints();
    assert(size(points, 1) == 3, '路径点数量错误');
    assert(size(points, 2) == 2, '路径点维度错误');
    
    % 测试路径距离计算
    totalDist = path.getTotalDistance();
    expectedDist = sqrt(2) + sqrt(2); % (0,0)到(1,1)再到(2,0)的距离
    assert(abs(totalDist - expectedDist) < 1e-6, '路径总距离计算错误');
    
    % 测试路径插值
    interpolatedPath = path.interpolate(0.1);
    assert(interpolatedPath.getLength() > 3, '路径插值失败');
    
    % 测试路径清空
    path.clear();
    assert(path.isEmpty(), '路径清空失败');
end

function testEnvironmentMap()
% 测试EnvironmentMap类的功能
    % 创建环境地图
    mapSize = [10, 10];
    resolution = 0.1;
    envMap = EnvironmentMap(mapSize, resolution);
    
    % 测试地图基本属性
    assert(isequal(envMap.getSize(), mapSize), '地图尺寸设置失败');
    assert(abs(envMap.getResolution() - resolution) < 1e-6, '地图分辨率设置失败');
    
    % 测试障碍物添加
    obstacle = Obstacle([2, 2], 0.5, 'circle');
    envMap.addObstacle(obstacle);
    
    % 测试碰撞检测
    assert(envMap.isCollision([2, 2]), '碰撞检测失败 - 障碍物中心');
    assert(~envMap.isCollision([5, 5]), '碰撞检测失败 - 自由空间');
    
    % 测试路径碰撞检测
    path = Path();
    path.addPoint([1, 1]);
    path.addPoint([3, 3]); % 穿过障碍物
    assert(envMap.isPathCollision(path), '路径碰撞检测失败');
    
    path.clear();
    path.addPoint([5, 5]);
    path.addPoint([6, 6]); % 不穿过障碍物
    assert(~envMap.isPathCollision(path), '路径无碰撞检测失败');
    
    % 测试地图更新
    envMap.updateMap();
    assert(envMap.isValid(), '地图有效性检查失败');
end

function testObstacle()
% 测试Obstacle类的功能
    % 测试圆形障碍物
    circleObstacle = Obstacle([1, 1], 0.5, 'circle');
    assert(strcmp(circleObstacle.getType(), 'circle'), '圆形障碍物类型错误');
    assert(circleObstacle.contains([1, 1]), '圆形障碍物包含检测失败 - 中心点');
    assert(circleObstacle.contains([1.3, 1]), '圆形障碍物包含检测失败 - 边界内');
    assert(~circleObstacle.contains([2, 1]), '圆形障碍物包含检测失败 - 边界外');
    
    % 测试矩形障碍物
    rectObstacle = Obstacle([2, 2], [1, 0.5], 'rectangle');
    assert(strcmp(rectObstacle.getType(), 'rectangle'), '矩形障碍物类型错误');
    assert(rectObstacle.contains([2, 2]), '矩形障碍物包含检测失败 - 中心点');
    assert(rectObstacle.contains([2.4, 2.2]), '矩形障碍物包含检测失败 - 边界内');
    assert(~rectObstacle.contains([3, 2]), '矩形障碍物包含检测失败 - 边界外');
    
    % 测试障碍物距离计算
    dist = circleObstacle.getDistance([2, 1]);
    expectedDist = 1 - 0.5; % 点到圆心距离减去半径
    assert(abs(dist - expectedDist) < 1e-6, '障碍物距离计算错误');
    
    % 测试障碍物边界
    bounds = circleObstacle.getBounds();
    assert(abs(bounds(1) - 0.5) < 1e-6, '障碍物边界计算错误 - xmin');
    assert(abs(bounds(2) - 1.5) < 1e-6, '障碍物边界计算错误 - xmax');
    assert(abs(bounds(3) - 0.5) < 1e-6, '障碍物边界计算错误 - ymin');
    assert(abs(bounds(4) - 1.5) < 1e-6, '障碍物边界计算错误 - ymax');
end