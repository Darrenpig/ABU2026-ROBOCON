function basicUsageExample()
% BASICUSAGEEXAMPLE ABU2026路径规划系统基本使用示例
% 
% 功能说明：
%   演示ABU2026路径规划系统的基本使用方法，包括：
%   - 环境地图创建和障碍物添加
%   - 机器人状态初始化
%   - 路径规划算法使用
%   - 路径执行和可视化
%
% 作者: ABU2026开发团队
% 日期: 2024年

    fprintf('=== ABU2026路径规划系统基本使用示例 ===\n\n');
    
    % 1. 创建环境地图
    fprintf('1. 创建环境地图...\n');
    mapSize = [20, 15]; % 地图尺寸 (米)
    resolution = 0.1;   % 地图分辨率 (米/像素)
    
    envMap = EnvironmentMap(mapSize, resolution);
    fprintf('   地图尺寸: %.1f x %.1f 米\n', mapSize(1), mapSize(2));
    fprintf('   分辨率: %.2f 米/像素\n', resolution);
    
    % 2. 添加障碍物
    fprintf('\n2. 添加障碍物...\n');
    
    % 圆形障碍物
    obstacle1 = Obstacle([8, 6], 1.5, 'circle');
    envMap.addObstacle(obstacle1);
    fprintf('   添加圆形障碍物: 中心(%.1f, %.1f), 半径%.1f米\n', 8, 6, 1.5);
    
    % 矩形障碍物
    obstacle2 = Obstacle([15, 10], 1.0, 'rectangle', [3, 2]);
    envMap.addObstacle(obstacle2);
    fprintf('   添加矩形障碍物: 中心(%.1f, %.1f), 尺寸%.1f x %.1f米\n', 15, 10, 3, 2);
    
    % 多边形障碍物
    vertices = [5, 12; 7, 12; 6, 14; 4, 14];
    obstacle3 = Obstacle([6, 13], 1.0, 'polygon', vertices);
    envMap.addObstacle(obstacle3);
    fprintf('   添加多边形障碍物: 4个顶点\n');
    
    % 3. 创建机器人
    fprintf('\n3. 创建机器人...\n');
    
    robotId = 'demo_robot';
    initialPos = [2, 2, 0]; % [x, y, theta]
    
    robot = RobotState(robotId, initialPos);
    robot.setMaxSpeed(2.0);        % 最大线速度 (米/秒)
    robot.setMaxAngularSpeed(1.5); % 最大角速度 (弧度/秒)
    robot.setRadius(0.3);          % 机器人半径 (米)
    
    fprintf('   机器人ID: %s\n', robotId);
    fprintf('   初始位置: (%.1f, %.1f, %.1f)\n', initialPos(1), initialPos(2), initialPos(3));
    fprintf('   最大速度: %.1f 米/秒\n', robot.getMaxSpeed());
    fprintf('   机器人半径: %.1f 米\n', robot.getRadius());
    
    % 4. 全局路径规划
    fprintf('\n4. 全局路径规划...\n');
    
    % 创建A*规划器
    globalPlanner = AStarPlanner();
    globalPlanner.setEnvironment(envMap);
    globalPlanner.setHeuristicWeight(1.2);
    
    % 设置起点和终点
    startPoint = [2, 2];
    goalPoint = [18, 12];
    
    fprintf('   使用A*算法\n');
    fprintf('   起点: (%.1f, %.1f)\n', startPoint(1), startPoint(2));
    fprintf('   终点: (%.1f, %.1f)\n', goalPoint(1), goalPoint(2));
    
    % 执行路径规划
    tic;
    globalPath = globalPlanner.planPath(startPoint, goalPoint);
    planningTime = toc;
    
    if ~isempty(globalPath) && globalPath.isValid()
        fprintf('   规划成功! 用时: %.3f 秒\n', planningTime);
        fprintf('   路径长度: %.2f 米\n', globalPath.getLength());
        fprintf('   路径点数: %d\n', globalPath.getNumWaypoints());
    else
        fprintf('   规划失败!\n');
        return;
    end
    
    % 5. 局部路径规划
    fprintf('\n5. 局部路径规划...\n');
    
    % 创建DWA规划器
    localPlanner = DWAPlanner();
    localPlanner.setEnvironment(envMap);
    localPlanner.setRobotParameters(robot.getMaxSpeed(), robot.getMaxAngularSpeed(), robot.getRadius());
    
    % 设置DWA参数
    dwaParams = struct();
    dwaParams.maxSpeed = robot.getMaxSpeed();
    dwaParams.maxAngularSpeed = robot.getMaxAngularSpeed();
    dwaParams.maxAccel = 1.0;
    dwaParams.maxAngularAccel = 2.0;
    dwaParams.velocityResolution = 0.1;
    dwaParams.angularResolution = 0.1;
    dwaParams.predictTime = 2.0;
    localPlanner.setParameters(dwaParams);
    
    fprintf('   使用DWA算法\n');
    fprintf('   预测时间: %.1f 秒\n', dwaParams.predictTime);
    
    % 6. 路径执行模拟
    fprintf('\n6. 路径执行模拟...\n');
    
    success = simulatePathExecution(robot, globalPath, localPlanner, envMap);
    
    if success
        fprintf('   路径执行成功!\n');
    else
        fprintf('   路径执行失败!\n');
    end
    
    % 7. 可视化结果
    fprintf('\n7. 可视化结果...\n');
    
    visualizeResults(envMap, globalPath, robot, startPoint, goalPoint);
    
    fprintf('\n=== 示例完成 ===\n');
end

function success = simulatePathExecution(robot, globalPath, localPlanner, envMap)
% 模拟路径执行
    success = true;
    
    try
        % 获取全局路径点
        globalWaypoints = globalPath.getWaypoints();
        
        % 当前位置
        currentPos = robot.getPosition();
        
        % 路径跟踪参数
        lookAheadDistance = 2.0; % 前瞻距离
        goalTolerance = 0.3;     % 目标容差
        
        fprintf('   开始路径跟踪...\n');
        
        % 路径跟踪循环
        waypointIndex = 1;
        totalDistance = 0;
        
        while waypointIndex <= size(globalWaypoints, 1)
            % 当前位置
            currentPos = robot.getPosition();
            
            % 寻找前瞻点
            lookAheadPoint = findLookAheadPoint(globalWaypoints, currentPos, lookAheadDistance, waypointIndex);
            
            % 局部路径规划
            localPath = localPlanner.planPath(currentPos(1:2), lookAheadPoint);
            
            if isempty(localPath) || ~localPath.isValid()
                fprintf('   局部路径规划失败\n');
                success = false;
                break;
            end
            
            % 执行局部路径
            localWaypoints = localPath.getWaypoints();
            
            for i = 1:min(5, size(localWaypoints, 1)) % 执行前5个点
                newPos = [localWaypoints(i, 1), localWaypoints(i, 2), 0];
                
                % 检查碰撞
                if envMap.checkCollision(newPos(1:2), robot.getRadius())
                    fprintf('   检测到碰撞!\n');
                    success = false;
                    return;
                end
                
                % 更新机器人位置
                oldPos = robot.getPosition();
                robot.updatePosition(newPos);
                
                % 计算移动距离
                distance = norm(newPos(1:2) - oldPos(1:2));
                totalDistance = totalDistance + distance;
                
                % 模拟时间延迟
                pause(0.05);
            end
            
            % 检查是否到达当前路径点
            distToWaypoint = norm(currentPos(1:2) - globalWaypoints(waypointIndex, :));
            if distToWaypoint < goalTolerance
                waypointIndex = waypointIndex + 1;
                fprintf('   到达路径点 %d\n', waypointIndex - 1);
            end
            
            % 检查是否到达最终目标
            finalGoal = globalWaypoints(end, :);
            distToGoal = norm(currentPos(1:2) - finalGoal);
            if distToGoal < goalTolerance
                fprintf('   到达最终目标!\n');
                break;
            end
        end
        
        fprintf('   总移动距离: %.2f 米\n', totalDistance);
        
    catch ME
        fprintf('   执行过程中发生错误: %s\n', ME.message);
        success = false;
    end
end

function lookAheadPoint = findLookAheadPoint(waypoints, currentPos, lookAheadDistance, startIndex)
% 寻找前瞻点
    lookAheadPoint = waypoints(end, :); % 默认为最后一个点
    
    for i = startIndex:size(waypoints, 1)
        distance = norm(waypoints(i, :) - currentPos(1:2));
        if distance >= lookAheadDistance
            lookAheadPoint = waypoints(i, :);
            break;
        end
    end
end

function visualizeResults(envMap, globalPath, robot, startPoint, goalPoint)
% 可视化结果
    try
        figure('Name', 'ABU2026路径规划结果', 'Position', [100, 100, 800, 600]);
        hold on;
        
        % 绘制地图边界
        mapSize = envMap.getSize();
        rectangle('Position', [0, 0, mapSize(1), mapSize(2)], 'EdgeColor', 'k', 'LineWidth', 2);
        
        % 绘制障碍物
        obstacles = envMap.getObstacles();
        for i = 1:length(obstacles)
            obstacle = obstacles{i};
            drawObstacle(obstacle);
        end
        
        % 绘制全局路径
        if ~isempty(globalPath) && globalPath.isValid()
            waypoints = globalPath.getWaypoints();
            plot(waypoints(:, 1), waypoints(:, 2), 'b-', 'LineWidth', 2, 'DisplayName', '全局路径');
            plot(waypoints(:, 1), waypoints(:, 2), 'bo', 'MarkerSize', 4, 'MarkerFaceColor', 'b');
        end
        
        % 绘制起点和终点
        plot(startPoint(1), startPoint(2), 'go', 'MarkerSize', 10, 'MarkerFaceColor', 'g', 'DisplayName', '起点');
        plot(goalPoint(1), goalPoint(2), 'ro', 'MarkerSize', 10, 'MarkerFaceColor', 'r', 'DisplayName', '终点');
        
        % 绘制机器人当前位置
        robotPos = robot.getPosition();
        robotRadius = robot.getRadius();
        circle = viscircles([robotPos(1), robotPos(2)], robotRadius, 'EdgeColor', 'm', 'LineWidth', 2);
        plot(robotPos(1), robotPos(2), 'mo', 'MarkerSize', 8, 'MarkerFaceColor', 'm', 'DisplayName', '机器人');
        
        % 设置图形属性
        axis equal;
        grid on;
        xlabel('X (米)');
        ylabel('Y (米)');
        title('ABU2026路径规划结果');
        legend('Location', 'best');
        
        % 设置坐标轴范围
        xlim([-1, mapSize(1) + 1]);
        ylim([-1, mapSize(2) + 1]);
        
        fprintf('   可视化图形已生成\n');
        
    catch ME
        fprintf('   可视化失败: %s\n', ME.message);
    end
end

function drawObstacle(obstacle)
% 绘制障碍物
    position = obstacle.getPosition();
    size = obstacle.getSize();
    type = obstacle.getType();
    
    switch type
        case 'circle'
            viscircles(position, size, 'EdgeColor', 'r', 'FaceColor', [1, 0.8, 0.8], 'FaceAlpha', 0.5);
            
        case 'rectangle'
            rectPos = [position(1) - size(1)/2, position(2) - size(2)/2, size(1), size(2)];
            rectangle('Position', rectPos, 'EdgeColor', 'r', 'FaceColor', [1, 0.8, 0.8], 'FaceAlpha', 0.5);
            
        case 'polygon'
            vertices = obstacle.getVertices();
            if ~isempty(vertices)
                patch(vertices(:, 1), vertices(:, 2), [1, 0.8, 0.8], 'EdgeColor', 'r', 'FaceAlpha', 0.5);
            end
    end
end