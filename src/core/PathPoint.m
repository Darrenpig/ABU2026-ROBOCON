classdef PathPoint < handle
    %PATHPOINT 路径点类
    %   表示路径规划中的单个路径点
    %   支持ABU2026比赛中5cm精度要求的路径点管理
    
    properties
        position        % 位置 [x, y, theta] (米, 米, 弧度)
        velocity        % 期望速度 [vx, vy, omega] (m/s, m/s, rad/s)
        acceleration    % 期望加速度 [ax, ay, alpha] (m/s², m/s², rad/s²)
        timestamp       % 时间戳 (秒)
        curvature       % 曲率 (1/米)
        pathLength      % 累积路径长度 (米)
        cost            % 路径代价
        parentIndex     % 父节点索引 (用于路径回溯)
        nodeType        % 节点类型 ('start', 'goal', 'waypoint', 'obstacle_avoidance')
        constraints     % 约束条件结构体
        metadata        % 元数据结构体
    end
    
    properties (Dependent)
        speed           % 线速度大小 (m/s)
        angularSpeed    % 角速度大小 (rad/s)
        isValid         % 是否为有效路径点
    end
    
    properties (Constant)
        PRECISION = 0.05;   % ABU2026要求的5cm精度
        MAX_SPEED = 2.0;    % 最大线速度 (m/s)
        MAX_ANGULAR_SPEED = pi; % 最大角速度 (rad/s)
    end
    
    methods
        function obj = PathPoint(position, varargin)
            %PATHPOINT 构造函数
            % 输入:
            %   position - 位置 [x, y] 或 [x, y, theta]
            %   varargin - 可选参数对
            %     'velocity' - 速度 [vx, vy, omega]
            %     'timestamp' - 时间戳
            %     'nodeType' - 节点类型
            %     'cost' - 路径代价
            %     'parentIndex' - 父节点索引
            
            % 解析输入参数
            p = inputParser;
            addRequired(p, 'position', @(x) isnumeric(x) && (length(x) == 2 || length(x) == 3));
            addParameter(p, 'velocity', [0, 0, 0], @(x) isnumeric(x) && length(x) == 3);
            addParameter(p, 'acceleration', [0, 0, 0], @(x) isnumeric(x) && length(x) == 3);
            addParameter(p, 'timestamp', 0, @isnumeric);
            addParameter(p, 'nodeType', 'waypoint', @ischar);
            addParameter(p, 'cost', 0, @isnumeric);
            addParameter(p, 'parentIndex', -1, @isnumeric);
            addParameter(p, 'curvature', 0, @isnumeric);
            addParameter(p, 'pathLength', 0, @isnumeric);
            
            parse(p, position, varargin{:});
            
            % 设置位置 (确保为3D)
            if length(position) == 2
                obj.position = [position, 0]; % 默认朝向为0
            else
                obj.position = position;
            end
            
            % 设置其他属性
            obj.velocity = p.Results.velocity;
            obj.acceleration = p.Results.acceleration;
            obj.timestamp = p.Results.timestamp;
            obj.nodeType = p.Results.nodeType;
            obj.cost = p.Results.cost;
            obj.parentIndex = p.Results.parentIndex;
            obj.curvature = p.Results.curvature;
            obj.pathLength = p.Results.pathLength;
            
            % 初始化约束条件
            obj.constraints = struct(...
                'maxSpeed', obj.MAX_SPEED, ...
                'maxAngularSpeed', obj.MAX_ANGULAR_SPEED, ...
                'minTurningRadius', 0.1, ...
                'safetyMargin', 0.1, ...
                'timeWindow', [0, inf]);
            
            % 初始化元数据
            obj.metadata = struct(...
                'createdTime', datetime('now'), ...
                'algorithm', '', ...
                'iteration', 0, ...
                'heuristic', 0, ...
                'gScore', inf, ...
                'fScore', inf, ...
                'visited', false, ...
                'inOpenSet', false);
        end
        
        function setPosition(obj, newPosition)
            %SETPOSITION 设置位置
            % 输入:
            %   newPosition - 新位置 [x, y] 或 [x, y, theta]
            
            if length(newPosition) == 2
                obj.position(1:2) = newPosition;
            elseif length(newPosition) == 3
                obj.position = newPosition;
            else
                error('Position must be 2D [x, y] or 3D [x, y, theta]');
            end
        end
        
        function setVelocity(obj, newVelocity)
            %SETVELOCITY 设置速度
            % 输入:
            %   newVelocity - 新速度 [vx, vy, omega]
            
            if length(newVelocity) == 3
                obj.velocity = newVelocity;
            else
                error('Velocity must be 3D [vx, vy, omega]');
            end
        end
        
        function setAcceleration(obj, newAcceleration)
            %SETACCELERATION 设置加速度
            % 输入:
            %   newAcceleration - 新加速度 [ax, ay, alpha]
            
            if length(newAcceleration) == 3
                obj.acceleration = newAcceleration;
            else
                error('Acceleration must be 3D [ax, ay, alpha]');
            end
        end
        
        function setCost(obj, newCost)
            %SETCOST 设置路径代价
            % 输入:
            %   newCost - 新代价值
            
            obj.cost = newCost;
        end
        
        function setParent(obj, parentIdx)
            %SETPARENT 设置父节点索引
            % 输入:
            %   parentIdx - 父节点索引
            
            obj.parentIndex = parentIdx;
        end
        
        function setCurvature(obj, kappa)
            %SETCURVATURE 设置曲率
            % 输入:
            %   kappa - 曲率值 (1/米)
            
            obj.curvature = kappa;
        end
        
        function setPathLength(obj, length)
            %SETPATHLENGTH 设置累积路径长度
            % 输入:
            %   length - 路径长度 (米)
            
            obj.pathLength = length;
        end
        
        function setNodeType(obj, type)
            %SETNODETYPE 设置节点类型
            % 输入:
            %   type - 节点类型字符串
            
            validTypes = {'start', 'goal', 'waypoint', 'obstacle_avoidance', 'junction', 'checkpoint'};
            if ismember(type, validTypes)
                obj.nodeType = type;
            else
                warning('Unknown node type: %s. Using default "waypoint"', type);
                obj.nodeType = 'waypoint';
            end
        end
        
        function setConstraint(obj, constraintName, value)
            %SETCONSTRAINT 设置约束条件
            % 输入:
            %   constraintName - 约束名称
            %   value - 约束值
            
            obj.constraints.(constraintName) = value;
        end
        
        function setMetadata(obj, key, value)
            %SETMETADATA 设置元数据
            % 输入:
            %   key - 元数据键
            %   value - 元数据值
            
            obj.metadata.(key) = value;
        end
        
        function dist = distanceTo(obj, otherPoint)
            %DISTANCETO 计算到另一个点的距离
            % 输入:
            %   otherPoint - 另一个PathPoint对象或位置向量
            % 输出:
            %   dist - 欧几里得距离 (米)
            
            if isa(otherPoint, 'PathPoint')
                otherPos = otherPoint.position(1:2);
            elseif isnumeric(otherPoint)
                otherPos = otherPoint(1:2);
            else
                error('Input must be PathPoint object or numeric position');
            end
            
            dist = norm(obj.position(1:2) - otherPos);
        end
        
        function angle = angleTo(obj, otherPoint)
            %ANGLETO 计算到另一个点的角度
            % 输入:
            %   otherPoint - 另一个PathPoint对象或位置向量
            % 输出:
            %   angle - 角度 (弧度)
            
            if isa(otherPoint, 'PathPoint')
                otherPos = otherPoint.position(1:2);
            elseif isnumeric(otherPoint)
                otherPos = otherPoint(1:2);
            else
                error('Input must be PathPoint object or numeric position');
            end
            
            deltaPos = otherPos - obj.position(1:2);
            angle = atan2(deltaPos(2), deltaPos(1));
        end
        
        function angleDiff = angleError(obj, targetAngle)
            %ANGLEERROR 计算角度误差
            % 输入:
            %   targetAngle - 目标角度 (弧度)
            % 输出:
            %   angleDiff - 角度误差 (弧度, -pi到pi)
            
            angleDiff = targetAngle - obj.position(3);
            
            % 归一化到[-pi, pi]
            while angleDiff > pi
                angleDiff = angleDiff - 2*pi;
            end
            while angleDiff < -pi
                angleDiff = angleDiff + 2*pi;
            end
        end
        
        function turningRadius = getTurningRadius(obj)
            %GETTURNINGRADIUS 计算转弯半径
            % 输出:
            %   turningRadius - 转弯半径 (米)
            
            if abs(obj.velocity(3)) < 1e-6
                turningRadius = inf; % 直线运动
            else
                linearSpeed = norm(obj.velocity(1:2));
                turningRadius = linearSpeed / abs(obj.velocity(3));
            end
        end
        
        function isReachable = isReachableFrom(obj, fromPoint, constraints)
            %ISREACHABLEFROM 检查是否可从某点到达
            % 输入:
            %   fromPoint - 起始点 (PathPoint对象或位置向量)
            %   constraints - 约束条件 (可选)
            % 输出:
            %   isReachable - 是否可达 (布尔值)
            
            if nargin < 3
                constraints = obj.constraints;
            end
            
            % 计算距离和角度
            dist = obj.distanceTo(fromPoint);
            
            % 检查距离约束
            if dist > constraints.maxSpeed * 1.0 % 假设1秒时间窗口
                isReachable = false;
                return;
            end
            
            % 检查转弯半径约束
            if isa(fromPoint, 'PathPoint')
                fromPos = fromPoint.position;
            else
                fromPos = [fromPoint, 0]; % 默认角度为0
            end
            
            requiredAngle = obj.angleTo(fromPoint);
            angleChange = abs(obj.angleError(requiredAngle));
            
            if angleChange > pi/2 % 大于90度转弯
                requiredRadius = dist / (2 * sin(angleChange/2));
                if requiredRadius < constraints.minTurningRadius
                    isReachable = false;
                    return;
                end
            end
            
            isReachable = true;
        end
        
        function quantizedPoint = quantize(obj)
            %QUANTIZE 量化路径点到精度网格
            % 输出:
            %   quantizedPoint - 量化后的PathPoint对象
            
            quantizedPos = round(obj.position / obj.PRECISION) * obj.PRECISION;
            quantizedPoint = PathPoint(quantizedPos, ...
                'velocity', obj.velocity, ...
                'timestamp', obj.timestamp, ...
                'nodeType', obj.nodeType, ...
                'cost', obj.cost, ...
                'parentIndex', obj.parentIndex);
        end
        
        function isEqual = equals(obj, otherPoint, tolerance)
            %EQUALS 检查两个路径点是否相等
            % 输入:
            %   otherPoint - 另一个PathPoint对象
            %   tolerance - 容差 (可选, 默认为PRECISION)
            % 输出:
            %   isEqual - 是否相等 (布尔值)
            
            if nargin < 3
                tolerance = obj.PRECISION;
            end
            
            if ~isa(otherPoint, 'PathPoint')
                isEqual = false;
                return;
            end
            
            positionDiff = norm(obj.position - otherPoint.position);
            isEqual = positionDiff < tolerance;
        end
        
        function newPoint = interpolate(obj, otherPoint, ratio)
            %INTERPOLATE 在两个路径点间插值
            % 输入:
            %   otherPoint - 另一个PathPoint对象
            %   ratio - 插值比例 (0-1)
            % 输出:
            %   newPoint - 插值后的PathPoint对象
            
            if ~isa(otherPoint, 'PathPoint')
                error('Input must be PathPoint object');
            end
            
            if ratio < 0 || ratio > 1
                error('Interpolation ratio must be between 0 and 1');
            end
            
            % 位置插值
            newPos = (1-ratio) * obj.position + ratio * otherPoint.position;
            
            % 角度插值 (处理角度环绕)
            angleDiff = otherPoint.position(3) - obj.position(3);
            while angleDiff > pi
                angleDiff = angleDiff - 2*pi;
            end
            while angleDiff < -pi
                angleDiff = angleDiff + 2*pi;
            end
            newPos(3) = obj.position(3) + ratio * angleDiff;
            
            % 速度插值
            newVel = (1-ratio) * obj.velocity + ratio * otherPoint.velocity;
            
            % 时间插值
            newTime = (1-ratio) * obj.timestamp + ratio * otherPoint.timestamp;
            
            % 代价插值
            newCost = (1-ratio) * obj.cost + ratio * otherPoint.cost;
            
            newPoint = PathPoint(newPos, ...
                'velocity', newVel, ...
                'timestamp', newTime, ...
                'cost', newCost, ...
                'nodeType', 'interpolated');
        end
        
        % 依赖属性的get方法
        function speed = get.speed(obj)
            %GET.SPEED 获取线速度大小
            speed = norm(obj.velocity(1:2));
        end
        
        function angularSpeed = get.angularSpeed(obj)
            %GET.ANGULARSPEED 获取角速度大小
            angularSpeed = abs(obj.velocity(3));
        end
        
        function valid = get.isValid(obj)
            %GET.ISVALID 检查路径点是否有效
            valid = true;
            
            % 检查位置是否为数值
            if ~isnumeric(obj.position) || any(~isfinite(obj.position))
                valid = false;
                return;
            end
            
            % 检查速度约束
            if obj.speed > obj.constraints.maxSpeed
                valid = false;
                return;
            end
            
            % 检查角速度约束
            if obj.angularSpeed > obj.constraints.maxAngularSpeed
                valid = false;
                return;
            end
            
            % 检查转弯半径约束
            turningRadius = obj.getTurningRadius();
            if turningRadius < obj.constraints.minTurningRadius
                valid = false;
                return;
            end
        end
        
        function pointStruct = toStruct(obj)
            %TOSTRUCT 转换为结构体
            pointStruct = struct();
            props = properties(obj);
            
            for i = 1:length(props)
                pointStruct.(props{i}) = obj.(props{i});
            end
        end
        
        function fromStruct(obj, pointStruct)
            %FROMSTRUCT 从结构体恢复
            fields = fieldnames(pointStruct);
            
            for i = 1:length(fields)
                if isprop(obj, fields{i})
                    obj.(fields{i}) = pointStruct.(fields{i});
                end
            end
        end
        
        function str = toString(obj)
            %TOSTRING 转换为字符串描述
            str = sprintf(['PathPoint: Pos=[%.3f,%.3f,%.3f], Vel=[%.2f,%.2f,%.2f], ' ...
                          'Type=%s, Cost=%.2f, Valid=%s'], ...
                         obj.position(1), obj.position(2), obj.position(3), ...
                         obj.velocity(1), obj.velocity(2), obj.velocity(3), ...
                         obj.nodeType, obj.cost, char(string(obj.isValid)));
        end
        
        function disp(obj)
            %DISP 显示路径点信息
            fprintf('%s\n', obj.toString());
        end
    end
    
    methods (Static)
        function points = createWaypoints(positions, varargin)
            %CREATEWAYPOINTS 批量创建路径点
            % 输入:
            %   positions - 位置矩阵 (N×2 或 N×3)
            %   varargin - 可选参数
            % 输出:
            %   points - PathPoint对象数组
            
            n = size(positions, 1);
            points(n) = PathPoint([0, 0]);
            
            for i = 1:n
                points(i) = PathPoint(positions(i, :), varargin{:});
            end
        end
        
        function distance = calculatePathLength(points)
            %CALCULATEPATHLENGTH 计算路径总长度
            % 输入:
            %   points - PathPoint对象数组
            % 输出:
            %   distance - 总路径长度 (米)
            
            if length(points) < 2
                distance = 0;
                return;
            end
            
            distance = 0;
            for i = 2:length(points)
                distance = distance + points(i).distanceTo(points(i-1));
            end
        end
        
        function smoothedPoints = smoothPath(points, smoothingFactor)
            %SMOOTHPATH 平滑路径
            % 输入:
            %   points - PathPoint对象数组
            %   smoothingFactor - 平滑因子 (0-1)
            % 输出:
            %   smoothedPoints - 平滑后的PathPoint对象数组
            
            if nargin < 2
                smoothingFactor = 0.5;
            end
            
            n = length(points);
            if n < 3
                smoothedPoints = points;
                return;
            end
            
            smoothedPoints = points; % 复制原始路径
            
            % 应用平滑滤波
            for iter = 1:3 % 多次迭代平滑
                for i = 2:n-1
                    prevPos = smoothedPoints(i-1).position;
                    currPos = smoothedPoints(i).position;
                    nextPos = smoothedPoints(i+1).position;
                    
                    % 计算平滑位置
                    smoothPos = currPos + smoothingFactor * ...
                        ((prevPos + nextPos) / 2 - currPos);
                    
                    smoothedPoints(i).setPosition(smoothPos);
                end
            end
        end
    end
end