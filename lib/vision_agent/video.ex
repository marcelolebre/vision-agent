defmodule VisionAgent.Video do
  @moduledoc """
  Extracts frames from demonstration videos using ffmpeg.
  This is the entry point for the teaching pipeline —
  give the agent a video of a human performing a task.
  """

  @frames_dir "/tmp/vision_agent_frames"

  @doc """
  Extract frames from a video file.

  Options:
    - :fps - frames per second to extract (default: 1)
    - :output_dir - where to save frames (default: /tmp/vision_agent_frames/<video_name>)
    - :format - output format (default: "png")
    - :quality - JPEG quality 1-31, lower=better (default: 2)
  """
  def extract_frames(video_path, opts \\ []) do
    unless File.exists?(video_path) do
      {:error, "Video file not found: #{video_path}"}
    else
      fps = Keyword.get(opts, :fps, 1)
      format = Keyword.get(opts, :format, "png")
      video_name = video_path |> Path.basename() |> Path.rootname()
      output_dir = Keyword.get(opts, :output_dir, Path.join(@frames_dir, video_name))

      File.mkdir_p!(output_dir)
      output_pattern = Path.join(output_dir, "frame_%04d.#{format}")

      args = [
        "-i", video_path,
        "-vf", "fps=#{fps}",
        "-q:v", "2",
        output_pattern
      ]

      case System.cmd("ffmpeg", args, stderr_to_stdout: true) do
        {output, 0} ->
          frames =
            output_dir
            |> File.ls!()
            |> Enum.filter(&String.ends_with?(&1, ".#{format}"))
            |> Enum.sort()
            |> Enum.map(&Path.join(output_dir, &1))

          {:ok, %{frames: frames, count: length(frames), output_dir: output_dir, log: output}}

        {error, code} ->
          {:error, "ffmpeg failed (exit #{code}): #{error}"}
      end
    end
  end

  @doc """
  Extract frames at key moments (scene changes) rather than fixed interval.
  More efficient for learning — captures only when something meaningful changes.
  """
  def extract_keyframes(video_path, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, 0.3)
    video_name = video_path |> Path.basename() |> Path.rootname()
    output_dir = Keyword.get(opts, :output_dir, Path.join(@frames_dir, "#{video_name}_key"))
    format = Keyword.get(opts, :format, "png")

    File.mkdir_p!(output_dir)
    output_pattern = Path.join(output_dir, "keyframe_%04d.#{format}")

    args = [
      "-i", video_path,
      "-vf", "select='gt(scene\\,#{threshold})',showinfo",
      "-vsync", "vfr",
      "-q:v", "2",
      output_pattern
    ]

    case System.cmd("ffmpeg", args, stderr_to_stdout: true) do
      {output, 0} ->
        frames =
          output_dir
          |> File.ls!()
          |> Enum.filter(&String.ends_with?(&1, ".#{format}"))
          |> Enum.sort()
          |> Enum.map(&Path.join(output_dir, &1))

        # Parse timestamps from ffmpeg showinfo output
        timestamps = parse_timestamps(output)

        {:ok, %{frames: frames, count: length(frames), timestamps: timestamps, output_dir: output_dir}}

      {error, code} ->
        {:error, "ffmpeg keyframe extraction failed (exit #{code}): #{error}"}
    end
  end

  @doc """
  Get video metadata (duration, resolution, fps).
  """
  def probe(video_path) do
    args = [
      "-v", "quiet",
      "-print_format", "json",
      "-show_format",
      "-show_streams",
      video_path
    ]

    case System.cmd("ffprobe", args, stderr_to_stdout: true) do
      {output, 0} ->
        Jason.decode(output)

      {error, code} ->
        {:error, "ffprobe failed (exit #{code}): #{error}"}
    end
  end

  # --- Helpers ---

  defp parse_timestamps(ffmpeg_output) do
    # Extract pts_time from showinfo filter output
    ~r/pts_time:(\d+\.?\d*)/
    |> Regex.scan(ffmpeg_output)
    |> Enum.map(fn [_, ts] -> String.to_float(ts) end)
  end
end
