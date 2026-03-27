defmodule VisionAgent.VideoTest do
  use ExUnit.Case, async: true

  alias VisionAgent.Video

  test "probe returns error for missing file" do
    assert {:error, _} = Video.probe("/nonexistent/video.mov")
  end

  test "extract_frames returns error for missing file" do
    assert {:error, "Video file not found: /nonexistent/video.mov"} =
             Video.extract_frames("/nonexistent/video.mov")
  end
end
