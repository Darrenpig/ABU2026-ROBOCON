classdef MultiRobotInterface < handle
    %MULTIROBOTINTERFACE 多机器人协调接口
    %   定义多机器人系统协调控制的统一接口
    %   支持单遥控+单自动的混合控制模式
    
    properties (Access = protected)
        RobotStates     % 机器人状态字典 containers.Map
        TaskQueue       % 任务队列
        CoordinationMode % 协调模式 ('hybrid', 'full_auto', 'full_manual')
        Logger          % 日志记录器
        SafetyChecker   % 安全检查器
    end
    
    methods (Abstract)
        % 任务分配
        task = assignTask(obj, robotId, taskType, parameters)
        % 输入:
        %   robotId - 机器人ID
        %   taskType - 任务类型 ('navigate', 'patrol', 'follow', 'stop')
        %   parameters - 任务参数结构体
        % 输出:
        %   task - 分配的任务对象
        
        % 获取机器人状态
        status = getRobotStatus(obj, robotId)
        % 输入:
        %   robotId - 机器人ID
        % 输出:
        %   status - RobotState对象
        
        % 运动协调
        result = coordinateMotion(obj, robotStates)
        % 输入:
        %   robotStates - 所有机器人状态数组
        % 输出:
        %   result - 协调结果结构体
    end
    
    methods
        function obj = MultiRobotInterface()
            %MULTIROBOTINTERFACE 构造函数
            obj.RobotStates = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.TaskQueue = {};
            obj.CoordinationMode = 'hybrid'; % 默认混合模式
            obj.Logger = [];
            obj.SafetyChecker = [];
        end
        
        function registerRobot(obj, robotId, robotState)
            %REGISTERROBOT 注册机器人
            obj.RobotStates(robotId) = robotState;
            obj.logInfo(sprintf('Robot %s registered', robotId));
        end
        
        function unregisterRobot(obj, robotId)
            %UNREGISTERROBOT 注销机器人
            if obj.RobotStates.isKey(robotId)
                obj.RobotStates.remove(robotId);
                obj.logInfo(sprintf('Robot %s unregistered', robotId));
            end
        end
        
        function robotIds = getRegisteredRobots(obj)
            %GETREGISTEREDROBOTS 获取已注册的机器人ID列表
            robotIds = keys(obj.RobotStates);
        end
        
        function setCoordinationMode(obj, mode)
            %SETCOORDINATIONMODE 设置协调模式
            validModes = {'hybrid', 'full_auto', 'full_manual'};
            if ismember(mode, validModes)
                obj.CoordinationMode = mode;
                obj.logInfo(sprintf('Coordination mode set to: %s', mode));
            else
                obj.logError(sprintf('Invalid coordination mode: %s', mode));
            end
        end
        
        function mode = getCoordinationMode(obj)
            %GETCOORDINATIONMODE 获取当前协调模式
            mode = obj.CoordinationMode;
        end
        
        function addTask(obj, robotId, taskType, parameters)
            %ADDTASK 添加任务到队列
            task = struct('RobotId', robotId, 'TaskType', taskType, ...
                         'Parameters', parameters, 'Timestamp', now, ...
                         'Status', 'pending');
            obj.TaskQueue{end+1} = task;
            obj.logInfo(sprintf('Task added for robot %s: %s', robotId, taskType));
        end
        
        function task = getNextTask(obj, robotId)
            %GETNEXTTASK 获取指定机器人的下一个任务
            task = [];
            for i = 1:length(obj.TaskQueue)
                if strcmp(obj.TaskQueue{i}.RobotId, robotId) && ...
                   strcmp(obj.TaskQueue{i}.Status, 'pending')
                    task = obj.TaskQueue{i};
                    obj.TaskQueue{i}.Status = 'assigned';
                    break;
                end
            end
        end
        
        function completeTask(obj, robotId, taskId)
            %COMPLETETASK 标记任务完成
            for i = 1:length(obj.TaskQueue)
                if strcmp(obj.TaskQueue{i}.RobotId, robotId)
                    obj.TaskQueue{i}.Status = 'completed';
                    obj.logInfo(sprintf('Task completed for robot %s', robotId));
                    break;
                end
            end
        end
        
        function updateRobotState(obj, robotId, newState)
            %UPDATEROBOTSTATE 更新机器人状态
            if obj.RobotStates.isKey(robotId)
                obj.RobotStates(robotId) = newState;
            end
        end
        
        function conflicts = checkCollisionRisk(obj)
            %CHECKCOLLISIONRISK 检查碰撞风险
            conflicts = {};
            robotIds = keys(obj.RobotStates);
            
            for i = 1:length(robotIds)
                for j = i+1:length(robotIds)
                    robot1 = obj.RobotStates(robotIds{i});
                    robot2 = obj.RobotStates(robotIds{j});
                    
                    % 计算距离
                    dist = norm(robot1.position(1:2) - robot2.position(1:2));
                    safeDistance = (robot1.size(1) + robot2.size(1)) / 2 + 0.2; % 20cm安全距离
                    
                    if dist < safeDistance
                        conflict = struct('Robot1', robotIds{i}, 'Robot2', robotIds{j}, ...
                                        'Distance', dist, 'SafeDistance', safeDistance);
                        conflicts{end+1} = conflict;
                    end
                end
            end
        end
        
        function setLogger(obj, logger)
            %SETLOGGER 设置日志记录器
            obj.Logger = logger;
        end
        
        function setSafetyChecker(obj, checker)
            %SETSAFETYCHECKER 设置安全检查器
            obj.SafetyChecker = checker;
        end
        
        function logInfo(obj, message)
            %LOGINFO 记录信息日志
            if ~isempty(obj.Logger)
                obj.Logger.info(sprintf('[MultiRobot] %s', message));
            end
        end
        
        function logError(obj, message)
            %LOGERROR 记录错误日志
            if ~isempty(obj.Logger)
                obj.Logger.error(sprintf('[MultiRobot] %s', message));
            end
        end
        
        function emergencyStop(obj, robotId)
            %EMERGENCYSTOP 紧急停止指定机器人
            if nargin < 2
                % 停止所有机器人
                robotIds = keys(obj.RobotStates);
                for i = 1:length(robotIds)
                    obj.emergencyStopSingle(robotIds{i});
                end
            else
                obj.emergencyStopSingle(robotId);
            end
        end
        
        function emergencyStopSingle(obj, robotId)
            %EMERGENCYSTOPSINGLE 紧急停止单个机器人
            if obj.RobotStates.isKey(robotId)
                robotState = obj.RobotStates(robotId);
                robotState.status = 'emergency_stop';
                robotState.velocity = [0, 0, 0];
                obj.RobotStates(robotId) = robotState;
                obj.logInfo(sprintf('Emergency stop activated for robot %s', robotId));
            end
        end
        
        function clearCompletedTasks(obj)
            %CLEARCOMPLETEDTASKS 清理已完成的任务
            obj.TaskQueue = obj.TaskQueue(~strcmp({obj.TaskQueue.Status}, 'completed'));
        end
    end
end