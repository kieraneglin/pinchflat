defmodule Pinchflat.Sources.SourcesSearchTest do
  use Pinchflat.DataCase

  import Pinchflat.SourcesFixtures

  alias Pinchflat.Sources

  describe "search/2" do
    test "matches part of the custom name, ignoring case" do
      source = source_fixture(custom_name: "Practical Engineering")
      source_fixture(custom_name: "Something Else")

      assert [found] = Sources.search("engineer")
      assert found.id == source.id
    end

    test "matches the collection (channel) name" do
      source = source_fixture(custom_name: "My nickname", collection_name: "Technology Connections")

      assert [found] = Sources.search("technology")
      assert found.id == source.id
    end

    test "returns sources ordered by name" do
      source_fixture(custom_name: "b match")
      source_fixture(custom_name: "A match")

      assert ["A match", "b match"] = Enum.map(Sources.search("match"), & &1.custom_name)
    end

    test "excludes sources marked for deletion" do
      source_fixture(custom_name: "Deleted channel", marked_for_deletion_at: DateTime.utc_now())

      assert [] = Sources.search("deleted")
    end

    test "returns nothing for a blank term" do
      source_fixture()

      assert [] = Sources.search("")
      assert [] = Sources.search("   ")
      assert [] = Sources.search(nil)
    end

    test "treats LIKE wildcards in the term literally" do
      source_fixture(custom_name: "100% Science")
      source_fixture(custom_name: "100 Science")

      assert ["100% Science"] = Enum.map(Sources.search("100%"), & &1.custom_name)
      assert [] = Sources.search("_")
    end

    test "respects the limit option" do
      for i <- 1..3, do: source_fixture(custom_name: "Channel #{i}")

      assert length(Sources.search("channel", limit: 2)) == 2
    end
  end
end
