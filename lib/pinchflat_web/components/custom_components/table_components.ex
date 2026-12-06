defmodule PinchflatWeb.CustomComponents.TableComponents do
  @moduledoc false
  use Phoenix.Component

  import PinchflatWeb.CoreComponents
  import PinchflatWeb.CustomComponents.TextComponents

  @doc """
  Renders a table component with the given rows and columns.

  ## Examples

      <.table rows={@users}>
        <:col :let={user} label="Name"><%= user.name %></:col>
      </.table>
  """
  attr :rows, :list, required: true
  attr :table_class, :string, default: ""
  attr :sort_key, :string, default: nil
  attr :sort_direction, :string, default: nil

  attr :row_item, :any,
    default: &Function.identity/1,
    doc: "the function for mapping each row before calling the :col and :action slots"

  slot :col, required: true do
    attr :label, :string
    attr :class, :string
    attr :sort_key, :string

    attr :mobile_hidden, :boolean,
      doc: "leaves the column out of the card layout used on small screens. Use for secondary columns"
  end

  # Below the md breakpoint each row is shown as a card instead of a table row. The
  # first column is the card's title, sharing its line with any unlabelled columns
  # (action buttons such as edit) and truncating to make room for them. Every other
  # column becomes a full-width "label: value" line below (the label comes from the
  # cell's data-label attribute). This is done with CSS on the same markup, not a
  # second rendering, so stateful content such as live components is only rendered
  # once.
  #
  # On wider screens it's a normal table that scrolls horizontally inside its own
  # wrapper, so anything after it (eg: pagination) stays in view.
  def table(assigns) do
    ~H"""
    <div class="max-w-full overflow-x-auto">
      <table class={["w-full table-auto block md:table bg-boxdark", @table_class]}>
        <thead class="hidden md:table-header-group">
          <tr class="text-left bg-meta-4">
            <th
              :for={col <- @col}
              class={["px-4 py-4 font-medium text-white", col[:sort_key] && "cursor-pointer"]}
              phx-click={col[:sort_key] && "sort_update"}
              phx-value-sort_key={col[:sort_key]}
            >
              <div class="relative">
                {col[:label]}
                <.icon
                  :if={to_string(@sort_key) == col[:sort_key]}
                  name={if @sort_direction == :asc, do: "hero-chevron-up", else: "hero-chevron-down"}
                  class="w-3 h-3 mt-2 ml-1 absolute"
                />
              </div>
            </th>
          </tr>
        </thead>
        <tbody class="block md:table-row-group">
          <tr
            :for={row <- @rows}
            class="flex flex-wrap items-center md:table-row py-3 md:py-0 border-b border-strokedark last:border-b-0 md:border-b-0 hover:bg-strokedark"
          >
            <td :for={col <- @col} data-label={col[:label]} class={cell_class(col)}>
              {render_slot(col, @row_item.(row))}
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    """
  end

  defp cell_class(col) do
    [
      "px-4 py-1 md:py-5 md:order-none",
      !sets_display?(col[:class]) && "flex items-center justify-between gap-4 md:table-cell",
      # Labelled columns become full-width "label: value" lines below the title.
      # Unlabelled ones (action buttons) sit on the title's line, pushed to its
      # right edge even when the title has a max width (eg: max-w-xs). Margins
      # don't apply to table cells, so ml-auto has no effect on wider screens.
      # Their buttons' own side margins are dropped on small screens so they line
      # up with the values below
      if(labelled?(col),
        do: "order-3 w-full md:w-auto before:content-[attr(data-label)] before:shrink-0 before:text-bodydark2",
        else: "order-2 ml-auto max-md:[&>*]:mx-0"
      ),
      "md:before:content-none",
      # The title takes the rest of its line and truncates
      "first:order-1 first:flex-1 first:min-w-0 first:w-auto first:block first:truncate",
      "first:text-base first:font-semibold first:before:content-none md:first:table-cell",
      col[:class],
      col[:mobile_hidden] && "hidden md:table-cell"
    ]
  end

  defp labelled?(col), do: col[:label] not in [nil, ""]

  # Columns like action buttons set their own display (eg: "flex justify-end").
  # Leave those alone so their desktop layout doesn't change.
  defp sets_display?(nil), do: false

  defp sets_display?(class) do
    class
    |> String.split()
    |> Enum.any?(&(&1 in ["flex", "inline-flex", "grid", "block", "inline-block"]))
  end

  @doc """
  Renders simple pagination controls for a table in a liveview.

  ## Examples

      <.live_pagination_controls page_number={@page} total_pages={@total_pages} />
  """
  attr :page_number, :integer, default: 1
  attr :total_pages, :integer, default: 1

  def live_pagination_controls(assigns) do
    ~H"""
    <nav>
      <ul class="flex flex-wrap items-center">
        <li>
          <span
            class={[
              "pagination-prev flex h-10 w-10 md:h-8 md:w-8 items-center justify-center rounded",
              @page_number != 1 && "cursor-pointer hover:bg-primary hover:text-white",
              @page_number <= 1 && "cursor-not-allowed"
            ]}
            phx-click={@page_number != 1 && "page_change"}
            phx-value-direction="dec"
          >
            <.icon name="hero-chevron-left" />
          </span>
        </li>
        <li>
          <span class="mx-2">
            Page <.localized_number number={@page_number} /> of <.localized_number number={@total_pages} />
          </span>
        </li>
        <li>
          <span
            class={[
              "pagination-next flex h-10 w-10 md:h-8 md:w-8 items-center justify-center rounded",
              @page_number != @total_pages && "cursor-pointer hover:bg-primary hover:text-white",
              @page_number >= @total_pages && "cursor-not-allowed"
            ]}
            phx-click={@page_number != @total_pages && "page_change"}
            phx-value-direction="inc"
          >
            <.icon name="hero-chevron-right" />
          </span>
        </li>
      </ul>
    </nav>
    """
  end
end
