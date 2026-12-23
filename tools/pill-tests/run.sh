#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
test_dir=$(mktemp -d /tmp/notch-pill.XXXXXX)
trap 'rm -rf "$test_dir"' EXIT
xcrun swiftc -default-isolation MainActor -parse-as-library -o "$test_dir/checks" \
  'The Notch/AgentBridge/AgentSessionStore.swift' \
  'The Notch/AgentBridge/AgentKind.swift' \
  'The Notch/AgentBridge/HookEvent.swift' \
  'The Notch/AgentBridge/AgentTool.swift' \
  'The Notch/AgentBridge/ApprovalQuestion.swift' \
  'The Notch/AgentBridge/T3CodeThreadDirectory.swift' \
  'The Notch/AgentBridge/TranscriptUsageReader.swift' \
  'The Notch/AgentBridge/CodexSessionReader.swift' \
  'The Notch/Integrations/AgentHost.swift' \
  'The Notch/AgentBridge/Install/AgentProvider.swift' \
  'The Notch/Integrations/ProcessInspector.swift' \
  'The Notch/Integrations/ProcessAncestryStrategy.swift' \
  'The Notch/Integrations/JumpTarget.swift' \
  'The Notch/Surfaces/Agents/SessionStatus+Presentation.swift' \
  'The Notch/Surfaces/System/NowPlaying/NowPlayingStatus.swift' \
  'The Notch/Surfaces/System/NowPlaying/MediaSource.swift' \
  'The Notch/Core/Theme.swift' \
  'The Notch/Core/Typography.swift' \
  'The Notch/Core/PixelGlyph.swift' \
  'The Notch/Core/NotchState.swift' \
  'The Notch/Core/NotchSettings.swift' \
  'The Notch/Core/SoundEffects.swift' \
  'The Notch/Core/MotionEnvironment.swift' \
  'The Notch/Core/NotchShape.swift' \
  'The Notch/Debug/DebugMotionTime.swift' \
  'The Notch/Surfaces/Agents/AgentActivityGlyph.swift' \
  'The Notch/Surfaces/Agents/ShoulderSpriteView.swift' \
  'The Notch/Surfaces/Media/LyricPill.swift' \
  'The Notch/Surfaces/Shell/FrameDrivenView.swift' \
  'The Notch/Surfaces/Shell/NotchFX.swift' \
  tools/pill-tests/PillTests.swift
"$test_dir/checks"
