--!nocheck
-- Test entry point: builds into the test place from test.project.json and runs every *.spec / *.test ModuleScript.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Jest = require(ReplicatedStorage.DevPackages.Jest)

local status, result = Jest.runCLI(ReplicatedStorage, {
	ci = true,
	verbose = true,
}, { ReplicatedStorage, ServerScriptService }):awaitStatus()

if status == "Rejected" then
	error(`Jest failed to run: {tostring(result)}`)
end

local results = result.results
if results.numFailedTestSuites > 0 or results.numFailedTests > 0 then
	error(`Tests failed: {results.numFailedTests} test(s) in {results.numFailedTestSuites} suite(s)`)
end

print(`All tests passed ({results.numPassedTests} tests)`)
