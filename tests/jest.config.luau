return {
	testMatch = { "**/*.spec", "**/*.test" },
	-- Only run our own tests. Installed packages (Packages, ServerPackages, DevPackages) ship test files
	-- of their own, which are not ours to run.
	testPathIgnorePatterns = { "Packages/_Index" },
}
