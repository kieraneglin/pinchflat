defmodule PinchflatWeb.CustomComponents.TableComponentsTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest
  import PinchflatWeb.CustomComponents.TableComponents

  describe "table/1" do
    test "scrolls horizontally inside its own wrapper" do
      assigns = %{rows: [%{name: "a"}]}

      html =
        rendered_to_string(~H"""
        <.table rows={@rows}>
          <:col :let={row} label="Name">{row.name}</:col>
        </.table>
        """)

      assert html =~ ~r/<div class="max-w-full overflow-x-auto">\s*<table/
    end

    test "hides mobile_hidden columns on small screens" do
      assigns = %{rows: [%{name: "a", size: "1 MB"}]}

      html =
        rendered_to_string(~H"""
        <.table rows={@rows}>
          <:col :let={row} label="Name">{row.name}</:col>
          <:col :let={row} label="Size" mobile_hidden>{row.size}</:col>
        </.table>
        """)

      # Once for the header cell and once for the row's cell
      assert length(Regex.scan(~r/hidden md:table-cell/, html)) == 2
      assert html =~ ~r/<th class="[^"]*hidden md:table-cell[^"]*">\s*<div class="relative">\s*Size/
    end
  end
end
