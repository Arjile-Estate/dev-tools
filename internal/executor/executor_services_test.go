package executor

import (
	"os"
	"path/filepath"
	"testing"

	"dev-tools/internal/config"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
)

func TestResolveComposeFileAgainstProjectDir(t *testing.T) {
	t.Run("relative file resolves against the project directory", func(t *testing.T) {
		original := config.ServicesConfig{Compose: &config.ComposeConfig{File: "docker-compose.yml"}}

		resolved := resolveComposeFileAgainstProjectDir(original, "/project")

		assert.Equal(t, filepath.Join("/project", "docker-compose.yml"), resolved.Compose.File)
		assert.Equal(t, "docker-compose.yml", original.Compose.File, "the step's config must not be mutated")
	})

	t.Run("absolute file is left unchanged", func(t *testing.T) {
		services := config.ServicesConfig{Compose: &config.ComposeConfig{File: "/elsewhere/compose.yml"}}

		resolved := resolveComposeFileAgainstProjectDir(services, "/project")

		assert.Equal(t, "/elsewhere/compose.yml", resolved.Compose.File)
	})

	t.Run("empty project directory leaves the file unchanged", func(t *testing.T) {
		services := config.ServicesConfig{Compose: &config.ComposeConfig{File: "docker-compose.yml"}}

		resolved := resolveComposeFileAgainstProjectDir(services, "")

		assert.Equal(t, "docker-compose.yml", resolved.Compose.File)
	})

	t.Run("no compose config is a no-op", func(t *testing.T) {
		resolved := resolveComposeFileAgainstProjectDir(config.ServicesConfig{}, "/project")

		assert.Nil(t, resolved.Compose)
	})
}

// A services: step run with -p <dir> from another cwd must look for the
// compose file in <dir>, not in the caller's cwd.
func TestExecuteCommandStep_ComposeFileResolvesAgainstProjectDirNotCwd(t *testing.T) {
	projectDir := t.TempDir()
	callerCwd := t.TempDir()

	oldDir, err := os.Getwd()
	require.NoError(t, err)
	require.NoError(t, os.Chdir(callerCwd))
	t.Cleanup(func() { require.NoError(t, os.Chdir(oldDir)) })

	step := config.CommandStep{
		Services: config.ServicesConfig{Compose: &config.ComposeConfig{File: "docker-compose.yml"}},
	}

	// The file exists in neither directory, so no docker call is made; the
	// error names the path that was actually checked.
	result := ExecuteCommandStep(step, "test-compose-project-dir", projectDir, nil)

	assert.False(t, result.Success)
	assert.Contains(t, result.Stderr, filepath.Join(projectDir, "docker-compose.yml"))
}
