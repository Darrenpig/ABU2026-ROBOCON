function runAllTests()
% RUNALLTESTS 运行ABU2026路径规划系统的所有测试用例
% 
% 用法:
%   runAllTests() - 运行所有测试
%
% 作者: ABU2026开发团队
% 日期: 2024

    fprintf('\n=== ABU2026路径规划系统测试套件 ===\n');
    fprintf('开始时间: %s\n\n', datestr(now));
    
    % 初始化测试结果
    testResults = struct();
    testResults.totalTests = 0;
    testResults.passedTests = 0;
    testResults.failedTests = 0;
    testResults.errors = {};
    
    % 添加源代码路径
    addpath(genpath(fullfile(fileparts(mfilename('fullpath')), '..', 'src')));
    
    try
        % 运行各模块测试
        fprintf('1. 运行核心数据结构测试...\n');
        result1 = runCoreDataStructureTests();
        testResults = mergeTestResults(testResults, result1);
        
        fprintf('\n2. 运行路径规划算法测试...\n');
        result2 = runPathPlanningTests();
        testResults = mergeTestResults(testResults, result2);
        
        fprintf('\n3. 运行多机器人协调测试...\n');
        result3 = runMultiRobotTests();
        testResults = mergeTestResults(testResults, result3);
        
        fprintf('\n4. 运行环境感知测试...\n');
        result4 = runPerceptionTests();
        testResults = mergeTestResults(testResults, result4);
        
        fprintf('\n5. 运行GUI组件测试...\n');
        result5 = runGUITests();
        testResults = mergeTestResults(testResults, result5);
        
        fprintf('\n6. 运行集成测试...\n');
        result6 = runIntegrationTests();
        testResults = mergeTestResults(testResults, result6);
        
    catch ME
        fprintf('测试执行过程中发生错误: %s\n', ME.message);
        testResults.errors{end+1} = ME.message;
        testResults.failedTests = testResults.failedTests + 1;
    end
    
    % 显示测试结果摘要
    displayTestSummary(testResults);
    
    % 生成测试报告
    generateTestReport(testResults);
    
    fprintf('\n测试完成时间: %s\n', datestr(now));
end

function mergedResult = mergeTestResults(result1, result2)
% 合并测试结果
    mergedResult = result1;
    mergedResult.totalTests = result1.totalTests + result2.totalTests;
    mergedResult.passedTests = result1.passedTests + result2.passedTests;
    mergedResult.failedTests = result1.failedTests + result2.failedTests;
    mergedResult.errors = [result1.errors, result2.errors];
end

function displayTestSummary(testResults)
% 显示测试结果摘要
    fprintf('\n=== 测试结果摘要 ===\n');
    fprintf('总测试数: %d\n', testResults.totalTests);
    fprintf('通过测试: %d\n', testResults.passedTests);
    fprintf('失败测试: %d\n', testResults.failedTests);
    
    if testResults.totalTests > 0
        successRate = testResults.passedTests / testResults.totalTests * 100;
        fprintf('成功率: %.1f%%\n', successRate);
    end
    
    if ~isempty(testResults.errors)
        fprintf('\n错误详情:\n');
        for i = 1:length(testResults.errors)
            fprintf('  %d. %s\n', i, testResults.errors{i});
        end
    end
    
    if testResults.failedTests == 0
        fprintf('\n✓ 所有测试通过！\n');
    else
        fprintf('\n✗ 有 %d 个测试失败\n', testResults.failedTests);
    end
end

function generateTestReport(testResults)
% 生成测试报告文件
    reportFile = fullfile(fileparts(mfilename('fullpath')), 'test_report.txt');
    
    fid = fopen(reportFile, 'w');
    if fid == -1
        fprintf('警告: 无法创建测试报告文件\n');
        return;
    end
    
    fprintf(fid, 'ABU2026路径规划系统测试报告\n');
    fprintf(fid, '生成时间: %s\n\n', datestr(now));
    fprintf(fid, '总测试数: %d\n', testResults.totalTests);
    fprintf(fid, '通过测试: %d\n', testResults.passedTests);
    fprintf(fid, '失败测试: %d\n', testResults.failedTests);
    
    if testResults.totalTests > 0
        successRate = testResults.passedTests / testResults.totalTests * 100;
        fprintf(fid, '成功率: %.1f%%\n', successRate);
    end
    
    if ~isempty(testResults.errors)
        fprintf(fid, '\n错误详情:\n');
        for i = 1:length(testResults.errors)
            fprintf(fid, '%d. %s\n', i, testResults.errors{i});
        end
    end
    
    fclose(fid);
    fprintf('测试报告已保存到: %s\n', reportFile);
end