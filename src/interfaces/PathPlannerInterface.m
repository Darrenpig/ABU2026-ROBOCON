classdef PathPlannerInterface < handle
    %PATHPLANNERINTERFACE 路径规划器接口
    %   定义所有路径规划算法必须实现的基本接口
    %   支持ABU2026机器人路径规划系统的统一接口标准
    
    properties (Abstract, Constant)
        AlgorithmName   % 算法名称
        AlgorithmType   % 算法类型 ('global', 'local', 'hybrid')
    end
    
    properties (Access = protected)
        Config          % 算法配置参数
        Logger          % 日志记录器
        Performance     % 性能统计
    end
    
    methods (Abstract)
        % 核心路径规划方法
        path = planPath(obj, start, goal, map, constraints)
        % 输入:
        %   start - 起始位置 [x, y, theta]
        %   goal - 目标位置 [x, y, theta] 
        %   map - 环境地图对象
        %   constraints - 约束条件结构体
        % 输出:
        %   path - Path对象，包含路径点和相关信息
        
        % 路径有效性验证
        isValid = validatePath(obj, path, map)
        % 输入:
        %   path - 待验证的路径对象
        %   map - 环境地图对象
        % 输出:
        %   isValid - 布尔值，路径是否有效
        
        % 路径代价计算
        cost = calculateCost(obj, path, criteria)
        % 输入:
        %   path - 路径对象
        %   criteria - 代价评估准则
        % 输出:
        %   cost - 路径总代价值
    end
    
    methods
        function obj = PathPlannerInterface()
            %PATHPLANNERINTERFACE 构造函数
            obj.Performance = struct('PlanningTime', [], 'PathLength', [], 'Success', []);
            obj.Logger = [];
        end
        
        function setConfig(obj, config)
            %SETCONFIG 设置算法配置参数
            obj.Config = config;
        end
        
        function config = getConfig(obj)
            %GETCONFIG 获取当前配置参数
            config = obj.Config;
        end
        
        function setLogger(obj, logger)
            %SETLOGGER 设置日志记录器
            obj.Logger = logger;
        end
        
        function logInfo(obj, message)
            %LOGINFO 记录信息日志
            if ~isempty(obj.Logger)
                obj.Logger.info(sprintf('[%s] %s', obj.AlgorithmName, message));
            end
        end
        
        function logError(obj, message)
            %LOGERROR 记录错误日志
            if ~isempty(obj.Logger)
                obj.Logger.error(sprintf('[%s] %s', obj.AlgorithmName, message));
            end
        end
        
        function updatePerformance(obj, planningTime, pathLength, success)
            %UPDATEPERFORMANCE 更新性能统计
            obj.Performance.PlanningTime(end+1) = planningTime;
            obj.Performance.PathLength(end+1) = pathLength;
            obj.Performance.Success(end+1) = success;
        end
        
        function stats = getPerformanceStats(obj)
            %GETPERFORMANCESTATS 获取性能统计信息
            if isempty(obj.Performance.PlanningTime)
                stats = struct();
                return;
            end
            
            stats.AvgPlanningTime = mean(obj.Performance.PlanningTime);
            stats.MaxPlanningTime = max(obj.Performance.PlanningTime);
            stats.MinPlanningTime = min(obj.Performance.PlanningTime);
            stats.AvgPathLength = mean(obj.Performance.PathLength);
            stats.SuccessRate = sum(obj.Performance.Success) / length(obj.Performance.Success);
            stats.TotalAttempts = length(obj.Performance.Success);
        end
        
        function reset(obj)
            %RESET 重置算法状态
            obj.Performance = struct('PlanningTime', [], 'PathLength', [], 'Success', []);
        end
    end
end