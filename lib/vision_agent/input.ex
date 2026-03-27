defmodule VisionAgent.Input do
  @moduledoc """
  Simulates mouse and keyboard input on macOS.
  Uses AppleScript/cliclick for local, VNC for VMs.
  """

  @doc "Click at screen coordinates (x, y)"
  def click(x, y, opts \\ []) do
    source = Keyword.get(opts, :source, :local)

    case source do
      :local -> click_local(x, y)
      {:vnc, _host, _port} -> click_vnc(x, y, opts)
    end
  end

  @doc "Double-click at screen coordinates"
  def double_click(x, y, opts \\ []) do
    source = Keyword.get(opts, :source, :local)

    case source do
      :local -> double_click_local(x, y)
    end
  end

  @doc "Right-click at screen coordinates"
  def right_click(x, y, opts \\ []) do
    source = Keyword.get(opts, :source, :local)

    case source do
      :local -> right_click_local(x, y)
    end
  end

  @doc "Type text string"
  def type_text(text, opts \\ []) do
    source = Keyword.get(opts, :source, :local)

    case source do
      :local -> type_local(text)
    end
  end

  @doc "Press a special key (return, tab, escape, etc.)"
  def press_key(key, opts \\ []) do
    source = Keyword.get(opts, :source, :local)

    case source do
      :local -> press_key_local(key)
    end
  end

  @doc "Press a keyboard shortcut (e.g., cmd+shift+n)"
  def shortcut(keys, opts \\ []) when is_list(keys) do
    source = Keyword.get(opts, :source, :local)

    case source do
      :local -> shortcut_local(keys)
    end
  end

  # --- Local macOS implementations ---

  defp click_local(x, y) do
    applescript("""
    tell application "System Events"
      click at {#{x}, #{y}}
    end tell
    """)
  end

  defp double_click_local(x, y) do
    applescript("""
    tell application "System Events"
      double click at {#{x}, #{y}}
    end tell
    """)
  end

  defp right_click_local(x, y) do
    # Use cliclick for right-click as AppleScript is limited
    case System.cmd("cliclick", ["rc:#{x},#{y}"], stderr_to_stdout: true) do
      {_, 0} -> :ok
      {err, _} -> {:error, err}
    end
  end

  defp type_local(text) do
    applescript("""
    tell application "System Events"
      keystroke "#{escape_applescript(text)}"
    end tell
    """)
  end

  defp press_key_local(key) do
    key_code = key_to_applescript(key)

    applescript("""
    tell application "System Events"
      key code #{key_code}
    end tell
    """)
  end

  defp shortcut_local(keys) do
    {modifiers, key} = parse_shortcut(keys)
    modifier_str = modifiers |> Enum.map(&"#{&1} down") |> Enum.join(", ")

    applescript("""
    tell application "System Events"
      keystroke "#{key}" using {#{modifier_str}}
    end tell
    """)
  end

  defp click_vnc(_x, _y, _opts) do
    # TODO: Implement VNC mouse click via protocol
    {:error, :not_implemented}
  end

  # --- Helpers ---

  defp applescript(script) do
    case System.cmd("osascript", ["-e", script], stderr_to_stdout: true) do
      {_, 0} -> :ok
      {error, _} -> {:error, "AppleScript failed: #{error}"}
    end
  end

  defp escape_applescript(text) do
    text
    |> String.replace("\\", "\\\\")
    |> String.replace("\"", "\\\"")
  end

  defp key_to_applescript(:return), do: 36
  defp key_to_applescript(:tab), do: 48
  defp key_to_applescript(:escape), do: 53
  defp key_to_applescript(:delete), do: 51
  defp key_to_applescript(:space), do: 49
  defp key_to_applescript(:up), do: 126
  defp key_to_applescript(:down), do: 125
  defp key_to_applescript(:left), do: 123
  defp key_to_applescript(:right), do: 124
  defp key_to_applescript(:f2), do: 120

  defp parse_shortcut(keys) do
    {modifiers, [key]} = Enum.split(keys, -1)
    {modifiers, key}
  end
end
