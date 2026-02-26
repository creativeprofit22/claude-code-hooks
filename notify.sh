#!/bin/bash
# Desktop Notification — pops a notification when Claude needs attention
# Notification hook
# Cross-platform: Linux, macOS, WSL2

notify() {
  local title="$1"
  local body="$2"

  # Method 1: macOS native notification
  if command -v osascript &>/dev/null; then
    osascript -e "display notification \"$body\" with title \"$title\"" 2>/dev/null && return 0
  fi

  # Method 2: PowerShell toast notification (WSL2)
  if command -v powershell.exe &>/dev/null; then
    powershell.exe -Command "
      [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] > \$null
      \$template = [Windows.UI.Notifications.ToastNotificationManager]::GetTemplateContent([Windows.UI.Notifications.ToastTemplateType]::ToastText02)
      \$textNodes = \$template.GetElementsByTagName('text')
      \$textNodes.Item(0).AppendChild(\$template.CreateTextNode('$title')) > \$null
      \$textNodes.Item(1).AppendChild(\$template.CreateTextNode('$body')) > \$null
      \$toast = [Windows.UI.Notifications.ToastNotification]::new(\$template)
      [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier('Claude Code').Show(\$toast)
    " 2>/dev/null && return 0
  fi

  # Method 3: notify-send (Linux with display server / WSLg)
  if command -v notify-send &>/dev/null; then
    notify-send "$title" "$body" 2>/dev/null && return 0
  fi

  # Method 4: Terminal bell as last resort
  echo -e "\a"
}

INPUT=$(cat)
TITLE=$(echo "$INPUT" | jq -r '.title // "Claude Code"')
BODY=$(echo "$INPUT" | jq -r '.body // "Claude Code needs your attention"')

notify "$TITLE" "$BODY"
exit 0
