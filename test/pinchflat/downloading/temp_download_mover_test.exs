defmodule Pinchflat.Downloading.TempDownloadMoverTest do
  use ExUnit.Case, async: false

  alias Pinchflat.Downloading.TempDownloadMover

  setup do
    root = Path.join([System.tmp_dir!(), "test", "temp_download_mover_#{System.unique_integer([:positive])}"])
    temp_dir = Path.join(root, "temp")
    media_dir = Path.join(root, "media")
    File.mkdir_p!(temp_dir)
    File.mkdir_p!(media_dir)

    original_media_dir = Application.get_env(:pinchflat, :media_directory)
    Application.put_env(:pinchflat, :media_directory, media_dir)
    Application.put_env(:pinchflat, :temp_download_directory, temp_dir)

    on_exit(fn ->
      Application.put_env(:pinchflat, :media_directory, original_media_dir)
      Application.delete_env(:pinchflat, :temp_download_directory)
      File.rm_rf!(root)
    end)

    {:ok, temp_dir: temp_dir, media_dir: media_dir}
  end

  defp write!(path, contents \\ "data") do
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, contents)
    path
  end

  describe "enabled?/0 and download_base_directory/0" do
    test "uses the temp directory when one is configured", %{temp_dir: temp_dir} do
      assert TempDownloadMover.enabled?()
      assert TempDownloadMover.download_base_directory() == temp_dir
    end

    test "uses the media directory when no temp directory is configured", %{media_dir: media_dir} do
      Application.delete_env(:pinchflat, :temp_download_directory)

      refute TempDownloadMover.enabled?()
      assert TempDownloadMover.download_base_directory() == media_dir
    end

    test "treats an empty string as not configured" do
      Application.put_env(:pinchflat, :temp_download_directory, "")

      refute TempDownloadMover.enabled?()
    end
  end

  describe "move_to_media_directory/1" do
    test "moves the media file and its sidecar files", %{temp_dir: temp_dir, media_dir: media_dir} do
      dir = Path.join(temp_dir, "Channel/Season 2026")
      video = write!(Path.join(dir, "Video.mp4"), "video")
      write!(Path.join(dir, "Video.info.json"))
      write!(Path.join(dir, "Video.en.srt"))
      write!(Path.join(dir, "Video-thumb.jpg"))

      assert {:ok, _} = TempDownloadMover.move_to_media_directory(%{"filepath" => video})

      final_dir = Path.join(media_dir, "Channel/Season 2026")
      assert File.read!(Path.join(final_dir, "Video.mp4")) == "video"

      for name <- ["Video.info.json", "Video.en.srt", "Video-thumb.jpg"] do
        assert File.exists?(Path.join(final_dir, name)), "expected #{name} to be moved"
      end

      refute File.exists?(video)
    end

    test "leaves files that only share a prefix with the media file", %{temp_dir: temp_dir, media_dir: media_dir} do
      video = write!(Path.join(temp_dir, "Video.mp4"))
      other = write!(Path.join(temp_dir, "Video 2.mp4"))
      other_thumb = write!(Path.join(temp_dir, "Video 2-thumb.jpg"))

      assert {:ok, _} = TempDownloadMover.move_to_media_directory(%{"filepath" => video})

      assert File.exists?(Path.join(media_dir, "Video.mp4"))
      assert File.exists?(other)
      assert File.exists?(other_thumb)
      refute File.exists?(Path.join(media_dir, "Video 2.mp4"))
    end

    test "doesn't move leftovers from an interrupted download", %{temp_dir: temp_dir, media_dir: media_dir} do
      video = write!(Path.join(temp_dir, "Video.mp4"))
      part = write!(Path.join(temp_dir, "Video.f137.mp4.part"))

      assert {:ok, _} = TempDownloadMover.move_to_media_directory(%{"filepath" => video})

      assert File.exists?(part)
      refute File.exists?(Path.join(media_dir, "Video.f137.mp4.part"))
    end

    test "rewrites every path that pointed into the temp directory", %{temp_dir: temp_dir, media_dir: media_dir} do
      video = write!(Path.join(temp_dir, "a/Video.mp4"))
      subtitle = write!(Path.join(temp_dir, "a/Video.en.srt"))
      infojson = write!(Path.join(temp_dir, "a/Video.info.json"))

      json = %{
        "filepath" => video,
        "infojson_filename" => infojson,
        "requested_subtitles" => %{"en" => %{"filepath" => subtitle, "ext" => "srt"}},
        "thumbnails" => [%{"url" => "https://example.com/t.jpg"}],
        "title" => "Video",
        "duration" => 60
      }

      assert {:ok, moved} = TempDownloadMover.move_to_media_directory(json)

      assert moved["filepath"] == Path.join(media_dir, "a/Video.mp4")
      assert moved["infojson_filename"] == Path.join(media_dir, "a/Video.info.json")
      assert moved["requested_subtitles"]["en"]["filepath"] == Path.join(media_dir, "a/Video.en.srt")
      assert moved["thumbnails"] == json["thumbnails"]
      assert moved["title"] == "Video"
      assert moved["duration"] == 60
    end

    test "replaces an existing file at the destination", %{temp_dir: temp_dir, media_dir: media_dir} do
      write!(Path.join(media_dir, "Video.mp4"), "old")
      video = write!(Path.join(temp_dir, "Video.mp4"), "new")

      assert {:ok, _} = TempDownloadMover.move_to_media_directory(%{"filepath" => video})

      assert File.read!(Path.join(media_dir, "Video.mp4")) == "new"
    end

    test "removes emptied directories but keeps the temp directory itself", %{temp_dir: temp_dir} do
      video = write!(Path.join(temp_dir, "Channel/Season 1/Video.mp4"))

      assert {:ok, _} = TempDownloadMover.move_to_media_directory(%{"filepath" => video})

      refute File.exists?(Path.join(temp_dir, "Channel"))
      assert File.dir?(temp_dir)
    end

    test "keeps directories that still hold other downloads", %{temp_dir: temp_dir} do
      video = write!(Path.join(temp_dir, "Channel/Video.mp4"))
      write!(Path.join(temp_dir, "Channel/Other.mp4"))

      assert {:ok, _} = TempDownloadMover.move_to_media_directory(%{"filepath" => video})

      assert File.exists?(Path.join(temp_dir, "Channel/Other.mp4"))
    end

    test "does nothing when the feature is disabled", %{temp_dir: temp_dir} do
      Application.delete_env(:pinchflat, :temp_download_directory)
      video = write!(Path.join(temp_dir, "Video.mp4"))
      json = %{"filepath" => video}

      assert {:ok, ^json} = TempDownloadMover.move_to_media_directory(json)
      assert File.exists?(video)
    end

    test "does nothing when the media file isn't in the temp directory", %{media_dir: media_dir} do
      json = %{"filepath" => Path.join(media_dir, "Video.mp4")}

      assert {:ok, ^json} = TempDownloadMover.move_to_media_directory(json)
    end

    test "doesn't treat a sibling directory with a shared prefix as the temp directory", %{temp_dir: temp_dir} do
      lookalike = write!(temp_dir <> "-other/Video.mp4")
      json = %{"filepath" => lookalike}

      assert {:ok, ^json} = TempDownloadMover.move_to_media_directory(json)
      assert File.exists?(lookalike)
    end

    test "returns an error when a file can't be moved", %{temp_dir: temp_dir, media_dir: media_dir} do
      video = write!(Path.join(temp_dir, "Video.mp4"))
      # A directory where the file needs to go makes the move fail
      File.mkdir_p!(Path.join(media_dir, "Video.mp4/blocker"))

      assert {:error, message} = TempDownloadMover.move_to_media_directory(%{"filepath" => video})
      assert message =~ "Failed to move"
      assert File.exists?(video)
    end
  end

  describe "copy_and_replace/2" do
    test "copies across and removes the source", %{temp_dir: temp_dir, media_dir: media_dir} do
      source = write!(Path.join(temp_dir, "Video.mp4"), "video")
      destination = Path.join(media_dir, "nested/Video.mp4")

      assert :ok = TempDownloadMover.copy_and_replace(source, destination)

      assert File.read!(destination) == "video"
      refute File.exists?(source)
      assert File.ls!(Path.dirname(destination)) == ["Video.mp4"]
    end

    test "leaves no partial file behind on failure", %{temp_dir: temp_dir, media_dir: media_dir} do
      source = Path.join(temp_dir, "missing.mp4")
      destination = Path.join(media_dir, "Video.mp4")

      assert {:error, _} = TempDownloadMover.copy_and_replace(source, destination)

      assert File.ls!(media_dir) == []
    end
  end
end
