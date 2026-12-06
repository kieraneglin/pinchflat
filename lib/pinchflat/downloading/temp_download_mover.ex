defmodule Pinchflat.Downloading.TempDownloadMover do
  @moduledoc """
  Optional support for downloading into a temporary directory and moving the
  finished files into the media directory afterwards (see issue #139).

  Enabled by setting `TEMP_DOWNLOAD_PATH`. yt-dlp then writes everything for a
  download (fragments, the merge, thumbnail, subtitles, info JSON) under that
  directory, using the same relative path it would have used in the media
  directory. Once the download succeeds, the files are moved into place and the
  paths in yt-dlp's JSON response are rewritten to point at their final location.

  This avoids yt-dlp's own `--paths temp:` option because yt-dlp doesn't report
  the final paths of every file when that's used (yt-dlp/yt-dlp#9445). Here yt-dlp
  only ever sees absolute paths inside the temp directory, so the paths it
  reports are correct and can be mapped to the media directory.

  Useful when the media directory is on a network share or slow disk: the many
  small writes of a download happen locally, and only the finished files are
  copied over.
  """

  require Logger

  # Leftovers of an interrupted yt-dlp run. Never move these.
  @ignored_suffixes [".part", ".ytdl"]

  @doc """
  Returns true if downloads should go through the temp download directory.

  Returns boolean()
  """
  def enabled? do
    temp_directory() not in [nil, ""]
  end

  @doc """
  The directory yt-dlp should write downloads into: the temp download directory
  if one is configured, otherwise the media directory.

  Returns binary()
  """
  def download_base_directory do
    if enabled?(), do: temp_directory(), else: media_directory()
  end

  @doc """
  Moves the files of a finished download from the temp download directory into
  the media directory and rewrites every path in `parsed_json` that pointed into
  the temp directory so it points at the moved file instead.

  The files moved are the media file itself plus every file next to it that
  shares its base name (eg: `name.info.json`, `name.en.srt`, `name-thumb.jpg`).

  Does nothing if the feature is disabled or the media file isn't inside the temp
  download directory.

  Returns {:ok, map()} | {:error, binary()}
  """
  def move_to_media_directory(parsed_json) do
    media_filepath = parsed_json["filepath"]

    if enabled?() && is_binary(media_filepath) && in_temp_directory?(media_filepath) do
      do_move(parsed_json, media_filepath)
    else
      {:ok, parsed_json}
    end
  end

  @doc """
  Moves a file, falling back to copying it when the source and destination are on
  different filesystems (eg: a local temp directory and a network share).

  The copy is written under a hidden temporary name and only renamed into place
  once its size matches the source, so media servers never see a partial file
  and an interrupted move never leaves a truncated file at the destination. Any
  existing file at the destination is replaced.

  Returns :ok | {:error, any()}
  """
  def move_file(source, destination) do
    with :ok <- File.mkdir_p(Path.dirname(destination)) do
      case File.rename(source, destination) do
        :ok -> :ok
        {:error, :exdev} -> copy_and_replace(source, destination)
        err -> err
      end
    end
  end

  @doc false
  # Public so the cross-filesystem path can be tested without a second filesystem
  def copy_and_replace(source, destination) do
    tmp_destination = Path.join(Path.dirname(destination), ".#{Path.basename(destination)}.pinchflat-tmp")

    with :ok <- File.mkdir_p(Path.dirname(destination)),
         {:ok, _bytes} <- File.copy(source, tmp_destination),
         :ok <- verify_same_size(source, tmp_destination),
         :ok <- File.rename(tmp_destination, destination) do
      File.rm(source)
    else
      err ->
        File.rm(tmp_destination)
        err
    end
  end

  defp do_move(parsed_json, media_filepath) do
    files = files_for_download(media_filepath)

    result =
      Enum.reduce_while(files, :ok, fn source, :ok ->
        destination = to_media_path(source)

        case move_file(source, destination) do
          :ok ->
            {:cont, :ok}

          {:error, reason} ->
            {:halt, {:error, "Failed to move #{source} to #{destination}: #{inspect(reason)}"}}
        end
      end)

    case result do
      :ok ->
        remove_empty_temp_directories(Path.dirname(media_filepath))
        Logger.debug("Moved #{length(files)} file(s) from the temp download directory into the media directory")

        {:ok, rewrite_paths(parsed_json)}

      {:error, message} ->
        Logger.error(message)

        {:error, message}
    end
  end

  # The media file and every file next to it whose name is the media file's base
  # name followed by "." or "-thumb." (the thumbnail naming used by
  # DownloadOptionBuilder). Matching on the separator keeps "Video 2.mp4" from
  # being picked up when moving "Video.mp4".
  defp files_for_download(media_filepath) do
    directory = Path.dirname(media_filepath)
    base_name = Path.basename(Path.rootname(media_filepath))

    case File.ls(directory) do
      {:ok, names} ->
        names
        |> Enum.filter(fn name ->
          (String.starts_with?(name, base_name <> ".") || String.starts_with?(name, base_name <> "-thumb.")) &&
            !String.ends_with?(name, @ignored_suffixes)
        end)
        |> Enum.map(&Path.join(directory, &1))
        |> Enum.filter(&File.regular?/1)

      {:error, _} ->
        []
    end
  end

  defp verify_same_size(source, destination) do
    case {File.stat(source), File.stat(destination)} do
      {{:ok, %{size: size}}, {:ok, %{size: size}}} -> :ok
      {{:ok, %{size: expected}}, {:ok, %{size: actual}}} -> {:error, {:size_mismatch, expected, actual}}
      {{:error, _} = err, _} -> err
      {_, {:error, _} = err} -> err
    end
  end

  # Removes now-empty directories from `directory` up to, but not including, the
  # temp download directory itself
  defp remove_empty_temp_directories(directory) do
    if in_temp_directory?(directory) && File.rmdir(directory) == :ok do
      remove_empty_temp_directories(Path.dirname(directory))
    end

    :ok
  end

  defp rewrite_paths(term) when is_map(term) do
    Map.new(term, fn {key, value} -> {key, rewrite_paths(value)} end)
  end

  defp rewrite_paths(term) when is_list(term), do: Enum.map(term, &rewrite_paths/1)

  defp rewrite_paths(term) when is_binary(term) do
    if in_temp_directory?(term), do: to_media_path(term), else: term
  end

  defp rewrite_paths(term), do: term

  defp to_media_path(temp_path) do
    Path.join(media_directory(), Path.relative_to(temp_path, temp_directory()))
  end

  defp in_temp_directory?(path) do
    String.starts_with?(path, String.trim_trailing(temp_directory(), "/") <> "/")
  end

  defp temp_directory, do: Application.get_env(:pinchflat, :temp_download_directory)
  defp media_directory, do: Application.get_env(:pinchflat, :media_directory)
end
