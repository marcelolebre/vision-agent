# Vision Agent 🎬🤖

An AI agent that learns to operate software by watching video demonstrations.

**Show it a video → It learns the workflow → It replays it autonomously.**

Built for automating legacy software, payroll platforms, and any GUI-based application that lacks an API.

## How It Works

```
┌─────────────────────────────────────────────────────┐
│  Layer 3: Teaching Pipeline                          │
│  Video → Frame extraction → Vision AI analysis       │
│  → Build reusable workflow model                     │
│  (How the agent LEARNS)                              │
├─────────────────────────────────────────────────────┤
│  Layer 2: Screen Recognition                         │
│  Known screens → Fast template matching              │
│  (How the agent navigates FAMILIAR territory)        │
├─────────────────────────────────────────────────────┤
│  Layer 1: Vision AI Safety Net                       │
│  Screenshot → GPT-4o/Claude Vision → Understanding   │
│  (How the agent handles the UNEXPECTED)              │
└─────────────────────────────────────────────────────┘
```

## Quick Start

### Prerequisites

- Elixir 1.17+
- ffmpeg (for video frame extraction)
- An Anthropic API key (for Claude Vision)
- macOS (for local screen capture and input simulation)

### Setup

```bash
# Clone and install
git clone <repo-url>
cd vision-agent
mix deps.get

# Set your API key
export ANTHROPIC_API_KEY=sk-ant-...
```

### First Test: Learn from a Video

Record a screen recording of yourself creating two folders on macOS and renaming them, then:

```bash
# Learn from the video
mix vision.learn path/to/video.mov --task "Create two folders on the desktop and rename them"

# List what was learned
mix vision.list

# Dry run (analyze without executing)
mix vision.execute <workflow_id> --dry-run

# Execute for real
mix vision.execute <workflow_id> --no-dry-run
```

### Via API

```bash
# Start the server
mix phx.server

# Learn from video
curl -X POST http://localhost:4000/api/workflows/learn \
  -H "Content-Type: application/json" \
  -d '{"video_path": "/path/to/video.mov", "task": "Create two folders and rename them"}'

# List workflows
curl http://localhost:4000/api/workflows

# Execute (dry run)
curl -X POST http://localhost:4000/api/workflows/<id>/execute \
  -d '{"dry_run": true}'
```

## Architecture

```
lib/
├── vision_agent/
│   ├── application.ex      # OTP application
│   ├── screen.ex            # Screenshot capture (macOS, VNC, VirtualBox)
│   ├── input.ex             # Mouse/keyboard simulation (AppleScript, cliclick)
│   ├── vision.ex            # Vision AI analysis (OpenAI, Anthropic)
│   ├── video.ex             # Video frame extraction (ffmpeg)
│   ├── workflow.ex          # Workflow data structure and persistence
│   ├── executor.ex          # Workflow execution with verification
│   ├── cli.ex               # Command-line interface
│   └── training/
│       └── learn_from_video.ex  # Teaching pipeline
├── vision_agent_web/
│   ├── endpoint.ex          # Phoenix HTTP endpoint
│   ├── router.ex            # API routes
│   └── controllers/
│       └── workflow_controller.ex
└── mix/tasks/
    ├── vision.learn.ex      # mix vision.learn
    ├── vision.list.ex       # mix vision.list
    └── vision.execute.ex    # mix vision.execute
```

## Supported Input Sources

| Source | Capture | Input | Status |
|--------|---------|-------|--------|
| macOS Local | `screencapture` | AppleScript/cliclick | ✅ Ready |
| VirtualBox VM | `VBoxManage` | VNC | 🔧 Basic |
| VNC Remote | `vncsnapshot` | VNC protocol | 🔧 Basic |
| QEMU/KVM | SPICE | SPICE protocol | 📋 Planned |

## Roadmap

- [x] Video frame extraction
- [x] Vision AI screen analysis
- [x] Workflow learning from video
- [x] Workflow execution with verification
- [x] Mix tasks CLI
- [x] REST API
- [ ] OCR-based template matching (Layer 2 optimization)
- [ ] Live recording mode (watch human in real-time)
- [ ] Multi-monitor support
- [ ] Jido integration for multi-agent orchestration
- [ ] OpenClaw integration for human-in-the-loop
- [ ] VM input via VNC protocol (full implementation)

## License

MIT
