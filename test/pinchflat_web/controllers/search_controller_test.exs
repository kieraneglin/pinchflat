defmodule PinchflatWeb.SearchControllerTest do
  use PinchflatWeb.ConnCase

  import Pinchflat.MediaFixtures
  import Pinchflat.SourcesFixtures

  describe "show search" do
    test "renders the page", %{conn: conn} do
      conn = get(conn, ~p"/search")
      assert html_response(conn, 200) =~ "Results"
    end

    test "lists matching sources with links to the source and its edit page", %{conn: conn} do
      source = source_fixture(custom_name: "Practical Engineering")

      html = conn |> get(~p"/search?q=engineering") |> html_response(200)

      assert html =~ "Sources"
      assert html =~ "Practical Engineering"
      assert html =~ ~p"/sources/#{source.id}"
      assert html =~ ~p"/sources/#{source.id}/edit"
    end

    test "omits the sources section when no source matches", %{conn: conn} do
      source_fixture(custom_name: "Practical Engineering")

      html = conn |> get(~p"/search?q=zzzz") |> html_response(200)

      refute html =~ "Practical Engineering"
      assert html =~ "No results found"
    end
  end

  describe "suggestions" do
    test "returns matching sources and media as JSON", %{conn: conn} do
      source = source_fixture(custom_name: "Practical Engineering")
      media_item = media_item_fixture(source_id: source.id, title: "Why engineering matters")

      body = conn |> get(~p"/search/suggestions?q=engineering") |> json_response(200)

      assert [%{"name" => "Practical Engineering", "url" => source_url, "edit_url" => edit_url}] = body["sources"]
      assert source_url == ~p"/sources/#{source.id}"
      assert edit_url == ~p"/sources/#{source.id}/edit"

      assert [%{"title" => "Why engineering matters", "url" => media_url}] = body["media"]
      assert media_url == ~p"/sources/#{source.id}/media/#{media_item.id}"
    end

    test "returns empty lists for a blank term", %{conn: conn} do
      source_fixture()

      body = conn |> get(~p"/search/suggestions?q=") |> json_response(200)

      assert body == %{"sources" => [], "media" => []}
    end
  end
end
