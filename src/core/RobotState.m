classdef RobotState < handle
    %ROBOTSTATE 机器人状态类
    %   存储和管理单个机器人的完整状态信息
    %   支持ABU2026比赛中40cm×40cm×40cm机器人的状态管理
    
    properties
        id              % 机器人ID (字符串)
        position        % 位置 [x, y, theta] (米, 米, 弧度)
        velocity        % 速度 [vx, vy, omega] (m/s, m/s, rad/s)
        acceleration    % 加速度 [ax, ay, alpha] (m/s², m/s², rad/s²)
        size            % 尺寸 [length, width, height] (米)
        status          % 状态枚举 ('idle', 'moving', 'error', 'emergency_stop')
        controlMode     % 控制模式 ('manual', 'auto', 'hybrid')
        timestamp       % 时间戳
        battery         % 电池电量 (0-100%)
        sensors         % 传感器状态结构体
        actuators       % 执行器状态结构体
        communication   % 通信状态结构体
        safety          % 安全状态结构体
        userData        % 用户数据结构体，用于存储路径等信息
        registrationTime    % 注册时间
        lastUpdateTime      % 最后更新时间
    end
    
    properties (Dependent)
        speed           % 线速度大小 (m/s)
        angularSpeed    % 角速度大小 (rad/s)
        isMoving        % 是否在运动
        isHealthy       % 是否健康
    end
    
    methods
        function obj = RobotState(robotId)
            %ROBOTSTATE 构造函数
            % 输入:
            %   robotId - 机器人ID (可选)
            
            if nargin < 1
                obj.id = sprintf('robot_%d', randi(9999));
            else
                obj.id = robotId;
            end
            
            % 初始化基本状态
            obj.position = [0, 0, 0];           % 原点位置
            obj.velocity = [0, 0, 0];           % 静止状态
            obj.acceleration = [0, 0, 0];       % 无加速度
            obj.size = [0.4, 0.4, 0.4];        % ABU2026标准尺寸40cm
            obj.status = 'idle';                % 空闲状态
            obj.controlMode = 'auto';           % 默认自动模式
            obj.timestamp = datetime('now');                % 当前时间
            obj.battery = 100;                  % 满电
            
            % 初始化传感器状态
            obj.sensors = struct(...
                'lidar', struct('status', 'ok', 'lastUpdate', datetime('now')), ...
                'camera', struct('status', 'ok', 'lastUpdate', datetime('now')), ...
                'imu', struct('status', 'ok', 'lastUpdate', datetime('now')), ...
                'encoder', struct('status', 'ok', 'lastUpdate', datetime('now')));
            
            % 初始化执行器状态
            obj.actuators = struct(...
                'leftMotor', struct('status', 'ok', 'power', 0), ...
                'rightMotor', struct('status', 'ok', 'power', 0), ...
                'servo', struct('status', 'ok', 'angle', 0));
            
            % 初始化通信状态
            obj.communication = struct(...
                'wifi', struct('status', 'connected', 'signalStrength', -50), ...
                'bluetooth', struct('status', 'disconnected', 'signalStrength', 0), ...
                'lastHeartbeat', datetime('now'));
            
            % 初始化安全状态
            obj.safety = struct(...
                'emergencyStop', false, ...
                'collisionRisk', false, ...
                'batteryLow', false, ...
                'sensorFailure', false, ...
                'communicationLoss', false);
            
            % 初始化用户数据
            obj.userData = struct(...
                'globalPath', [], ...
                'localPath', [], ...
                'target', []);
            
            % 初始化时间属性
            obj.registrationTime = datetime('now');
            obj.lastUpdateTime = datetime('now');
        end
        
        function updatePosition(obj, newPosition)
            %UPDATEPOSITION 更新位置信息
            % 输入:
            %   newPosition - 新位置 [x, y, theta]
            
            if length(newPosition) == 3
                obj.position = newPosition;
                obj.timestamp = datetime('now');
            else
                error('Position must be a 3-element vector [x, y, theta]');
            end
        end
        
        function updateVelocity(obj, newVelocity)
            %UPDATEVELOCITY 更新速度信息
            % 输入:
            %   newVelocity - 新速度 [vx, vy, omega]
            
            if length(newVelocity) == 3
                obj.velocity = newVelocity;
                obj.timestamp = datetime('now');
            else
                error('Velocity must be a 3-element vector [vx, vy, omega]');
            end
        end
        
        function updateAcceleration(obj, newAcceleration)
            %UPDATEACCELERATION 更新加速度信息
            % 输入:
            %   newAcceleration - 新加速度 [ax, ay, alpha]
            
            if length(newAcceleration) == 3
                obj.acceleration = newAcceleration;
                obj.timestamp = datetime('now');
            else
                error('Acceleration must be a 3-element vector [ax, ay, alpha]');
            end
        end
        
        function setStatus(obj, newStatus)
            %SETSTATUS 设置机器人状态
            % 输入:
            %   newStatus - 新状态 ('idle', 'moving', 'error', 'emergency_stop')
            
            validStatuses = {'idle', 'moving', 'error', 'emergency_stop'};
            if ismember(newStatus, validStatuses)
                obj.status = newStatus;
                obj.timestamp = datetime('now');
                
                % 更新安全状态
                if strcmp(newStatus, 'emergency_stop')
                    obj.safety.emergencyStop = true;
                    obj.velocity = [0, 0, 0];
                elseif strcmp(newStatus, 'error')
                    obj.safety.sensorFailure = true;
                end
            else
                error('Invalid status. Must be one of: %s', strjoin(validStatuses, ', '));
            end
        end
        
        function setControlMode(obj, newMode)
            %SETCONTROLMODE 设置控制模式
            % 输入:
            %   newMode - 新控制模式 ('manual', 'auto', 'hybrid')
            
            validModes = {'manual', 'auto', 'hybrid'};
            if ismember(newMode, validModes)
                obj.controlMode = newMode;
                obj.timestamp = datetime('now');
            else
                error('Invalid control mode. Must be one of: %s', strjoin(validModes, ', '));
            end
        end
        
        function updateBattery(obj, batteryLevel)
            %UPDATEBATTERY 更新电池电量
            % 输入:
            %   batteryLevel - 电池电量 (0-100)
            
            if batteryLevel >= 0 && batteryLevel <= 100
                obj.battery = batteryLevel;
                obj.timestamp = datetime('now');
                
                % 检查低电量警告
                if batteryLevel < 20
                    obj.safety.batteryLow = true;
                else
                    obj.safety.batteryLow = false;
                end
            else
                error('Battery level must be between 0 and 100');
            end
        end
        
        function updateSensorStatus(obj, sensorType, status, data)
            %UPDATESENSORSTATUS 更新传感器状态
            % 输入:
            %   sensorType - 传感器类型 ('lidar', 'camera', 'imu', 'encoder')
            %   status - 状态 ('ok', 'warning', 'error')
            %   data - 传感器数据 (可选)
            
            if isfield(obj.sensors, sensorType)
                obj.sensors.(sensorType).status = status;
                obj.sensors.(sensorType).lastUpdate = datetime('now');
                
                if nargin > 3
                    obj.sensors.(sensorType).data = data;
                end
                
                % 检查传感器故障
                if strcmp(status, 'error')
                    obj.safety.sensorFailure = true;
                end
                
                obj.timestamp = datetime('now');
            else
                error('Unknown sensor type: %s', sensorType);
            end
        end
        
        function updateActuatorStatus(obj, actuatorType, status, value)
            %UPDATEACTUATORSTATUS 更新执行器状态
            % 输入:
            %   actuatorType - 执行器类型 ('leftMotor', 'rightMotor', 'servo')
            %   status - 状态 ('ok', 'warning', 'error')
            %   value - 执行器数值 (功率或角度)
            
            if isfield(obj.actuators, actuatorType)
                obj.actuators.(actuatorType).status = status;
                
                if nargin > 3
                    if contains(actuatorType, 'Motor')
                        obj.actuators.(actuatorType).power = value;
                    elseif strcmp(actuatorType, 'servo')
                        obj.actuators.(actuatorType).angle = value;
                    end
                end
                
                obj.timestamp = datetime('now');
            else
                error('Unknown actuator type: %s', actuatorType);
            end
        end
        
        function updateCommunication(obj, commType, status, signalStrength)
            %UPDATECOMMUNICATION 更新通信状态
            % 输入:
            %   commType - 通信类型 ('wifi', 'bluetooth')
            %   status - 状态 ('connected', 'disconnected', 'weak')
            %   signalStrength - 信号强度 (dBm)
            
            if isfield(obj.communication, commType)
                obj.communication.(commType).status = status;
                
                if nargin > 3
                    obj.communication.(commType).signalStrength = signalStrength;
                end
                
                obj.communication.lastHeartbeat = datetime('now');
                
                % 检查通信丢失
                if strcmp(status, 'disconnected')
                    obj.safety.communicationLoss = true;
                else
                    obj.safety.communicationLoss = false;
                end
                
                obj.timestamp = datetime('now');
            else
                error('Unknown communication type: %s', commType);
            end
        end
        
        function setCollisionRisk(obj, hasRisk)
            %SETCOLLISIONRISK 设置碰撞风险状态
            % 输入:
            %   hasRisk - 是否有碰撞风险 (布尔值)
            
            obj.safety.collisionRisk = hasRisk;
            obj.timestamp = datetime('now');
        end
        
        function emergencyStop(obj)
            %EMERGENCYSTOP 紧急停止
            obj.setStatus('emergency_stop');
            obj.velocity = [0, 0, 0];
            obj.acceleration = [0, 0, 0];
            obj.safety.emergencyStop = true;
        end
        
        function resume(obj)
            %RESUME 恢复正常状态
            if strcmp(obj.status, 'emergency_stop')
                obj.setStatus('idle');
                obj.safety.emergencyStop = false;
            end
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
        
        function moving = get.isMoving(obj)
            %GET.ISMOVING 检查是否在运动
            moving = obj.speed > 0.01 || obj.angularSpeed > 0.01; % 1cm/s或0.01rad/s阈值
        end
        
        function healthy = get.isHealthy(obj)
            %GET.ISHEALTHY 检查机器人是否健康
            safetyFields = fieldnames(obj.safety);
            healthy = true;
            
            for i = 1:length(safetyFields)
                if obj.safety.(safetyFields{i})
                    healthy = false;
                    break;
                end
            end
            
            % 检查电池电量
            if obj.battery < 10
                healthy = false;
            end
            
            % 检查通信超时
            timeSinceHeartbeat = seconds(datetime('now') - obj.communication.lastHeartbeat);
            if timeSinceHeartbeat > 5 % 5秒超时
                healthy = false;
            end
        end
        
        function stateStruct = toStruct(obj)
            %TOSTRUCT 转换为结构体
            stateStruct = struct();
            props = properties(obj);
            
            for i = 1:length(props)
                stateStruct.(props{i}) = obj.(props{i});
            end
        end
        
        function fromStruct(obj, stateStruct)
            %FROMSTRUCT 从结构体恢复状态
            fields = fieldnames(stateStruct);
            
            for i = 1:length(fields)
                if isprop(obj, fields{i})
                    obj.(fields{i}) = stateStruct.(fields{i});
                end
            end
        end
        
        function str = toString(obj)
            %TOSTRING 转换为字符串描述
            str = sprintf(['Robot %s: Pos=[%.2f,%.2f,%.2f], Vel=[%.2f,%.2f,%.2f], ' ...
                          'Status=%s, Mode=%s, Battery=%.1f%%, Healthy=%s'], ...
                         obj.id, obj.position(1), obj.position(2), obj.position(3), ...
                         obj.velocity(1), obj.velocity(2), obj.velocity(3), ...
                         obj.status, obj.controlMode, obj.battery, ...
                         char(string(obj.isHealthy)));
        end
        
        function disp(obj)
            %DISP 显示机器人状态
            fprintf('%s\n', obj.toString());
        end
    end
end