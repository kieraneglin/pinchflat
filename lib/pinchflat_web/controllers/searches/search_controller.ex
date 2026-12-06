defmodule PinchflatWeb.Searches.SearchController do
  use PinchflatWeb, :controller

  alias Pinchflat.Media
  alias Pinchflat.Sources

  @suggestion_limit 5

  def show(conn, params) do
    search_term = Map.get(params, "q", "")
    search_results = Media.search(search_term)
    source_results = Sources.search(search_term)

    render(conn, :show, search_term: search_term, search_results: search_results, source_results: source_results)
  end

  @doc """
  Returns a few matching sources and media items as JSON for the live search
  dropdown in the header.
  """
  def suggestions(conn, params) do
    search_term = Map.get(params, "q", "")

    sources =
      search_term
      |> Sources.search(limit: @suggestion_limit)
      |> Enum.map(fn source ->
        %{name: source.custom_name, url: ~p"/sources/#{source.id}", edit_url: ~p"/sources/#{source.id}/edit"}
      end)

    media =
      search_term
      |> Media.search(limit: @suggestion_limit)
      |> Enum.map(fn media_item ->
        %{title: media_item.title, url: ~p"/sources/#{media_item.source_id}/media/#{media_item.id}"}
      end)

    json(conn, %{sources: sources, media: media})
  end
end
