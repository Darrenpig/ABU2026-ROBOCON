function performanceTest()
% PERFORMANCETEST ABU2026系统性能测试示例
% 
% 功能说明：
%   对ABU2026路径规划系统进行全面的性能测试，包括：
%   - 路径规划算法性能测试
%   - 多机器人协调性能测试
%   - 环境感知处理性能测试
%   - GUI响应性能测试
%   - 内存和CPU使用率测试
%   - 压力测试和稳定性测试
%
% 作者: ABU2026开发团队
% 日期: 2024年

    fprintf('=== ABU2026系统性能测试 ===\n\n');
    
    % 初始化测试环境
    fprintf('初始化测试环境...\n');
    testResults = initializeTestEnvironment();
    
    % 1. 路径规划算法性能测试
    fprintf('\n1. 路径规划算法性能测试...\n');
    planningResults = testPathPlanningPerformance();
    testResults.pathPlanning = planningResults;
    
    % 2. 多机器人协调性能测试
    fprintf('\n2. 多机器人协调性能测试...\n');
    coordinationResults = testMultiRobotCoordination();
    testResults.coordination = coordinationResults;
    
    % 3. 环境感知性能测试
    fprintf('\n3. 环境感知性能测试...\n');
    perceptionResults = testPerceptionPerformance();
    testResults.perception = perceptionResults;
    
    % 4. GUI性能测试
    fprintf('\n4. GUI性能测试...\n');
    guiResults = testGUIPerformance();
    testResults.gui = guiResults;
    
    % 5. 系统资源使用测试
    fprintf('\n5. 系统资源使用测试...\n');
    resourceResults = testSystemResources();
    testResults.resources = resourceResults;
    
    % 6. 压力测试
    fprintf('\n6. 系统压力测试...\n');
    stressResults = testSystemStress();
    testResults.stress = stressResults;
    
    % 7. 生成性能报告
    fprintf('\n7. 生成性能报告...\n');
    generatePerformanceReport(testResults);
    
    fprintf('\n=== 性能测试完成 ===\n');
end

function testResults = initializeTestEnvironment()
% 初始化测试环境
    testResults = struct();
    testResults.startTime = tic;
    testResults.testDate = datestr(now, 'yyyy-mm-dd HH:MM:SS');
    testResults.matlabVersion = version;
    testResults.systemInfo = getSystemInfo();
    
    fprintf('   测试开始时间: %s\n', testResults.testDate);
    fprintf('   MATLAB版本: %s\n', testResults.matlabVersion);
    fprintf('   系统信息: %s\n', testResults.systemInfo.os);
end

function systemInfo = getSystemInfo()
% 获取系统信息
    systemInfo = struct();
    
    try
        if ispc
            systemInfo.os = 'Windows';
            [~, result] = system('wmic cpu get name /value');
            systemInfo.cpu = strtrim(result);
            [~, result] = system('wmic computersystem get TotalPhysicalMemory /value');
            systemInfo.memory = strtrim(result);
        elseif ismac
            systemInfo.os = 'macOS';
            [~, result] = system('sysctl -n machdep.cpu.brand_string');
            systemInfo.cpu = strtrim(result);
            [~, result] = system('sysctl -n hw.memsize');
            systemInfo.memory = strtrim(result);
        else
            systemInfo.os = 'Linux';
            [~, result] = system('cat /proc/cpuinfo | grep "model name" | head -1');
            systemInfo.cpu = strtrim(result);
            [~, result] = system('cat /proc/meminfo | grep MemTotal');
            systemInfo.memory = strtrim(result);
        end
    catch
        systemInfo.os = 'Unknown';
        systemInfo.cpu = 'Unknown';
        systemInfo.memory = 'Unknown';
    end
end

function results = testPathPlanningPerformance()
% 测试路径规划算法性能
    results = struct();
    
    % 创建测试环境
    mapSizes = {[10, 10], [20, 15], [30, 25], [50, 40]};
    obstacleRatios = [0.1, 0.2, 0.3, 0.4]; % 障碍物密度
    algorithms = {'AStar', 'RRTStar', 'Dijkstra', 'DWA', 'TEB', 'VFH'};
    
    fprintf('   测试不同地图尺寸和障碍物密度...\n');
    
    for i = 1:length(mapSizes)
        mapSize = mapSizes{i};
        fprintf('     地图尺寸: %dx%d\n', mapSize(1), mapSize(2));
        
        for j = 1:length(obstacleRatios)
            obstacleRatio = obstacleRatios(j);
            
            % 创建测试地图
            envMap = createTestMap(mapSize, obstacleRatio);
            
            % 测试每个算法
            for k = 1:length(algorithms)
                algorithm = algorithms{k};
                
                % 执行性能测试
                perfData = testAlgorithmPerformance(algorithm, envMap);
                
                % 存储结果
                testKey = sprintf('map_%dx%d_obs_%.1f_%s', mapSize(1), mapSize(2), obstacleRatio, algorithm);
                results.(testKey) = perfData;
            end
        end
    end
    
    % 计算统计信息
    results.summary = calculatePlanningStatistics(results);
    
    fprintf('   路径规划性能测试完成\n');
end

function envMap = createTestMap(mapSize, obstacleRatio)
% 创建测试地图
    resolution = 0.1;
    envMap = EnvironmentMap(mapSize, resolution);
    
    % 计算障碍物数量
    mapArea = mapSize(1) * mapSize(2);
    numObstacles = round(mapArea * obstacleRatio / 4); % 假设平均障碍物面积为4平方米
    
    % 随机添加障碍物
    for i = 1:numObstacles
        x = rand() * mapSize(1);
        y = rand() * mapSize(2);
        radius = 0.5 + rand() * 1.0; % 0.5-1.5米半径
        
        obstacle = Obstacle([x, y], 1.0, 'circle', radius);
        envMap.addObstacle(obstacle);
    end
end

function perfData = testAlgorithmPerformance(algorithm, envMap)
% 测试单个算法性能
    perfData = struct();
    perfData.algorithm = algorithm;
    perfData.planningTimes = [];
    perfData.pathLengths = [];
    perfData.pathQualities = [];
    perfData.successRate = 0;
    
    % 创建规划器
    planner = createPlanner(algorithm, envMap);
    
    if isempty(planner)
        fprintf('       %s: 规划器创建失败\n', algorithm);
        return;
    end
    
    % 执行多次测试
    numTests = 20;
    successCount = 0;
    
    for i = 1:numTests
        % 随机生成起点和终点
        mapSize = envMap.getSize();
        startPoint = [rand() * mapSize(1), rand() * mapSize(2)];
        goalPoint = [rand() * mapSize(1), rand() * mapSize(2)];
        
        % 确保起点和终点不在障碍物内
        while envMap.checkCollision(startPoint, 0.3)
            startPoint = [rand() * mapSize(1), rand() * mapSize(2)];
        end
        
        while envMap.checkCollision(goalPoint, 0.3)
            goalPoint = [rand() * mapSize(1), rand() * mapSize(2)];
        end
        
        % 执行路径规划
        tic;
        try
            path = planner.planPath(startPoint, goalPoint);
            planningTime = toc;
            
            if ~isempty(path) && path.isValid()
                successCount = successCount + 1;
                perfData.planningTimes(end+1) = planningTime;
                perfData.pathLengths(end+1) = path.getLength();
                perfData.pathQualities(end+1) = evaluatePathQuality(path, envMap);
            end
        catch
            toc; % 停止计时
        end
    end
    
    % 计算统计信息
    perfData.successRate = successCount / numTests;
    
    if ~isempty(perfData.planningTimes)
        perfData.avgPlanningTime = mean(perfData.planningTimes);
        perfData.maxPlanningTime = max(perfData.planningTimes);
        perfData.minPlanningTime = min(perfData.planningTimes);
        perfData.avgPathLength = mean(perfData.pathLengths);
        perfData.avgPathQuality = mean(perfData.pathQualities);
    else
        perfData.avgPlanningTime = inf;
        perfData.maxPlanningTime = inf;
        perfData.minPlanningTime = inf;
        perfData.avgPathLength = inf;
        perfData.avgPathQuality = 0;
    end
    
    fprintf('       %s: 成功率=%.1f%%, 平均时间=%.3fs\n', ...
            algorithm, perfData.successRate * 100, perfData.avgPlanningTime);
end

function planner = createPlanner(algorithm, envMap)
% 创建规划器
    planner = [];
    
    try
        switch algorithm
            case 'AStar'
                planner = AStarPlanner();
            case 'RRTStar'
                planner = RRTStarPlanner();
            case 'Dijkstra'
                planner = DijkstraPlanner();
            case 'DWA'
                planner = DWAPlanner();
            case 'TEB'
                planner = TEBPlanner();
            case 'VFH'
                planner = VFHPlanner();
        end
        
        if ~isempty(planner)
            planner.setEnvironment(envMap);
        end
    catch
        planner = [];
    end
end

function quality = evaluatePathQuality(path, envMap)
% 评估路径质量
    quality = 0;
    
    if isempty(path) || ~path.isValid()
        return;
    end
    
    waypoints = path.getWaypoints();
    
    % 计算路径平滑度
    smoothness = calculatePathSmoothness(waypoints);
    
    % 计算安全距离
    safetyScore = calculateSafetyScore(waypoints, envMap);
    
    % 计算路径效率（长度与直线距离的比值）
    pathLength = path.getLength();
    directDistance = norm(waypoints(end, :) - waypoints(1, :));
    efficiency = directDistance / pathLength;
    
    % 综合质量评分
    quality = 0.4 * smoothness + 0.4 * safetyScore + 0.2 * efficiency;
end

function smoothness = calculatePathSmoothness(waypoints)
% 计算路径平滑度
    if size(waypoints, 1) < 3
        smoothness = 1.0;
        return;
    end
    
    totalCurvature = 0;
    
    for i = 2:size(waypoints, 1)-1
        p1 = waypoints(i-1, :);
        p2 = waypoints(i, :);
        p3 = waypoints(i+1, :);
        
        % 计算曲率
        v1 = p2 - p1;
        v2 = p3 - p2;
        
        if norm(v1) > 0 && norm(v2) > 0
            angle = acos(dot(v1, v2) / (norm(v1) * norm(v2)));
            totalCurvature = totalCurvature + abs(angle);
        end
    end
    
    % 平滑度评分（曲率越小越平滑）
    smoothness = exp(-totalCurvature / size(waypoints, 1));
end

function safetyScore = calculateSafetyScore(waypoints, envMap)
% 计算安全评分
    safetyScore = 1.0;
    
    obstacles = envMap.getObstacles();
    if isempty(obstacles)
        return;
    end
    
    minDistance = inf;
    
    for i = 1:size(waypoints, 1)
        point = waypoints(i, :);
        
        for j = 1:length(obstacles)
            obstacle = obstacles{j};
            distance = obstacle.distanceToPoint(point);
            minDistance = min(minDistance, distance);
        end
    end
    
    % 安全评分（距离越大越安全）
    safetyScore = min(1.0, minDistance / 2.0);
end

function summary = calculatePlanningStatistics(results)
% 计算规划统计信息
    summary = struct();
    
    fieldNames = fieldnames(results);
    algorithms = {'AStar', 'RRTStar', 'Dijkstra', 'DWA', 'TEB', 'VFH'};
    
    for i = 1:length(algorithms)
        algorithm = algorithms{i};
        
        times = [];
        successRates = [];
        pathLengths = [];
        
        for j = 1:length(fieldNames)
            fieldName = fieldNames{j};
            if contains(fieldName, algorithm) && isstruct(results.(fieldName))
                data = results.(fieldName);
                if isfield(data, 'avgPlanningTime') && isfinite(data.avgPlanningTime)
                    times(end+1) = data.avgPlanningTime;
                    successRates(end+1) = data.successRate;
                    pathLengths(end+1) = data.avgPathLength;
                end
            end
        end
        
        if ~isempty(times)
            summary.(algorithm) = struct();
            summary.(algorithm).avgTime = mean(times);
            summary.(algorithm).avgSuccessRate = mean(successRates);
            summary.(algorithm).avgPathLength = mean(pathLengths);
        end
    end
end

function results = testMultiRobotCoordination()
% 测试多机器人协调性能
    results = struct();
    
    robotCounts = [2, 3, 4, 5];
    scenarios = {'formation', 'transport', 'coverage'};
    
    fprintf('   测试不同机器人数量和协调场景...\n');
    
    for i = 1:length(robotCounts)
        numRobots = robotCounts(i);
        
        for j = 1:length(scenarios)
            scenario = scenarios{j};
            
            fprintf('     测试 %d 机器人 %s 场景...\n', numRobots, scenario);
            
            % 执行协调性能测试
            perfData = testCoordinationScenario(numRobots, scenario);
            
            testKey = sprintf('robots_%d_%s', numRobots, scenario);
            results.(testKey) = perfData;
        end
    end
    
    fprintf('   多机器人协调性能测试完成\n');
end

function perfData = testCoordinationScenario(numRobots, scenario)
% 测试协调场景性能
    perfData = struct();
    perfData.numRobots = numRobots;
    perfData.scenario = scenario;
    
    % 创建测试环境
    envMap = EnvironmentMap([20, 15], 0.1);
    
    % 创建机器人
    robots = {};
    for i = 1:numRobots
        robotId = sprintf('test_robot_%d', i);
        position = [2 + (i-1)*2, 2, 0];
        robot = RobotState(robotId, position);
        robot.setMaxSpeed(2.0);
        robot.setRadius(0.3);
        robots{end+1} = robot;
    end
    
    % 创建协调控制器
    coordinator = MultiRobotCoordinator();
    coordinator.setEnvironment(envMap);
    
    for i = 1:length(robots)
        coordinator.addRobot(robots{i});
    end
    
    % 执行测试
    numTests = 10;
    executionTimes = [];
    successCount = 0;
    
    for test = 1:numTests
        tic;
        success = executeCoordinationTest(coordinator, scenario);
        executionTime = toc;
        
        if success
            successCount = successCount + 1;
            executionTimes(end+1) = executionTime;
        end
    end
    
    % 计算统计信息