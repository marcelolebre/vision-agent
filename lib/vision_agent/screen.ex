defmodule VisionAgent.Screen do
  @moduledoc """
  Captures screenshots from the current display.
  Uses macOS `screencapture` for local, VNC snapshot for VMs.
  """

  @screenshots_dir "/tmp/vision_agent_screenshots"

  def capture(opts \\ []) do
    source = Keyword.get(opts, :source, :local)
    File.mkdir_p!(@screenshots_dir)

    case source do
      :local -> capture_local()
      {:vnc, host, port} -> capture_vnc(host, port)
      {:virtualbox, vm_name} -> capture_virtualbox(vm_name)
    end
  end

  defp capture_local do
    path = screenshot_path()

    case System.cmd("screencapture", ["-x", "-C", path], stderr_to_stdout: true) do
      {_, 0} -> {:ok, path}
      {error, _} -> {:error, "screencapture failed: #{error}"}
    end
  end

  defp capture_vnc(host, port) do
    path = screenshot_path()

    case System.cmd("vncsnapshot", ["#{host}:#{port}", path], stderr_to_stdout: true) do
      {_, 0} -> {:ok, path}
      {error, _} -> {:error, "vncsnapshot failed: #{error}"}
    end
  end

  defp capture_virtualbox(vm_name) do
    path = screenshot_path()

    case System.cmd("VBoxManage", ["controlvm", vm_name, "screenshotpng", path],
           stderr_to_stdout: true
         ) do
      {_, 0} -> {:ok, path}
      {error, _} -> {:error, "VBoxManage screenshot failed: #{error}"}
    end
  end

  defp screenshot_path do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    Path.join(@screenshots_dir, "screen_#{timestamp}.png")
  end
end
