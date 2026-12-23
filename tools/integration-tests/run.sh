#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
test_dir=$(mktemp -d /tmp/notch-integration.XXXXXX)
trap 'rm -rf "$test_dir"' EXIT
xcrun swiftc -default-isolation MainActor -parse-as-library -o "$test_dir/checks" \
  'The Notch/AgentBridge/Install/AgentProvider.swift' \
  'The Notch/AgentBridge/Install/HookInstaller.swift' \
  'The Notch/AgentBridge/Install/ProviderHookInstaller.swift' \
  'The Notch/AgentBridge/Install/AgentCLIDetector.swift' \
  'The Notch/AgentBridge/AgentKind.swift' \
  'The Notch/Core/PixelGlyph.swift' \
  'The Notch/AgentBridge/HookEvent.swift' \
  'The Notch/AgentBridge/AgentTool.swift' \
  'The Notch/AgentBridge/ApprovalQuestion.swift' \
  'The Notch/AgentBridge/CodexSessionReader.swift' \
  'The Notch/Integrations/AgentHost.swift' \
  'The Notch/Integrations/ProcessInspector.swift' \
  'The Notch/Integrations/ProcessAncestryStrategy.swift' \
  'The Notch/AgentBridge/AgentSessionStore.swift' \
  'The Notch/AgentBridge/T3CodeThreadDirectory.swift' \
  'The Notch/AgentBridge/TranscriptUsageReader.swift' \
  'The Notch/Integrations/JumpTarget.swift' \
  'The Notch/Surfaces/Agents/SessionStatus+Presentation.swift' \
  'The Notch/Surfaces/System/NowPlaying/NowPlayingStatus.swift' \
  'The Notch/Surfaces/System/NowPlaying/MediaSource.swift' \
  'The Notch/Core/Theme.swift' \
  'The Notch/Core/Typography.swift' \
  'The Notch/Core/NotchState.swift' \
  'The Notch/Core/NotchSettings.swift' \
  'The Notch/Core/SoundEffects.swift' \
  tools/integration-tests/IntegrationTests.swift
"$test_dir/checks" "$@" --plugin-output "$test_dir/plugin.mjs"
node --experimental-vm-modules tools/integration-tests/opencode.test.mjs "$test_dir/plugin.mjs"
