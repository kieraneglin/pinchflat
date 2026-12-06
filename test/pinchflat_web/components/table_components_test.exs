defmodule PinchflatWeb.CustomComponents.TableComponentsTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest
  import PinchflatWeb.CustomComponents.TableComponents

  defp render_table(assigns) do
    rendered_to_string(~H"""
    <.table rows={@rows}>
      <:col :let={row} label="Name">{row.name}</:col>
      <:col :let={row} label="Size" mobile_hidden>{row.size}</:col>
      <:col :let={_row} label="" class="flex justify-end">edit</:col>
    </.table>
    """)
  end

  describe "table/1" do
    setup do
      {:ok, html: render_table(%{rows: [%{name: "a", size: "1 MB"}]})}
    end

    test "scrolls horizontally inside its own wrapper", %{html: html} do
      assert html =~ ~r/<div class="max-w-full overflow-x-auto">\s*<table/
    end

    test "hides the header row on small screens", %{html: html} do
      assert html =~ ~s(<thead class="hidden md:table-header-group">)
    end

    test "labels each cell so it can be shown as a card line", %{html: html} do
      assert html =~ ~s(data-label="Name")
      assert html =~ ~s(data-label="Size")
      assert html =~ "before:content-[attr(data-label)]"
    end

    test "leaves mobile_hidden columns out of the card layout", %{html: html} do
      assert [_] = Regex.scan(~r/<td[^>]*data-label="Size"[^>]*hidden md:table-cell/, html)
      refute html =~ ~r/<td[^>]*data-label="Name"[^>]*hidden md:table-cell/
    end

    test "puts unlabelled (action) columns on the title's line and the rest below", %{html: html} do
      [actions_cell] = Regex.run(~r/<td[^>]*data-label=""[^>]*>/, html)
      [size_cell] = Regex.run(~r/<td[^>]*data-label="Size"[^>]*>/, html)

      assert actions_cell =~ "order-2 ml-auto"
      assert size_cell =~ "order-3 w-full"
      assert html =~ "first:order-1 first:flex-1 first:min-w-0"
    end

    test "keeps the display class of columns that set their own", %{html: html} do
      [actions_cell] = Regex.run(~r/<td[^>]*data-label=""[^>]*>/, html)

      assert actions_cell =~ "flex justify-end"
      refute actions_cell =~ "md:table-cell"
      refute actions_cell =~ "before:content-[attr(data-label)]"
    end
  end
end
