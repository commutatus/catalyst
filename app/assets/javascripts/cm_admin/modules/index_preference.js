$(document).on("click", '[data-behaviour="manage-column-checkbox"]', function (e) {
  const columnItem = $(this).closest("[data-section='index-preference-item']");

  if ($(this).is(":checked")) {
    const visibleselectedColumnsList = $(".visible-columns-list");
    columnItem.appendTo(visibleselectedColumnsList);
    visibleselectedColumnsList.find("[data-section='index-preference-item'] input[type='checkbox']").each(function() {
      const name = $(this).attr("name");
      if (name === "index_preference[hidden_columns][]") {
        $(this).attr("name", "index_preference[visible_columns][]");
      }
    });
  } else {
    const hiddenColumnsList = $(".hidden-columns-list");
    columnItem.prependTo(hiddenColumnsList);
    hiddenColumnsList.find("[data-section='index-preference-item'] input[type='checkbox']").each(function() {
      const name = $(this).attr("name");
      if (name === "index_preference[visible_columns][]") {
        $(this).attr("name", "index_preference[hidden_columns][]");
      }
    });
  }

  // Toggle visibility of hidden column wrapper
  if ($(".hidden-columns-list [data-section='index-preference-item']").length > 0) {
    $(".hidden-columns-wrapper").removeClass('hidden');
  } else {
    $(".hidden-columns-wrapper").addClass('hidden');
  }
});

$(document).on("change", '[data-behaviour="cm-per-page"]', function (e) {
  const perPage = $(this).val();
  const table_name = $(this).data("table-name");
  $.ajax({
    url: "/cm_admin/" + table_name + "/index_preference",
    type: "POST",
    data: {
      index_preference: {
        per_page: perPage,
        table_name: table_name,
        associated_table_name: $(this).data("associated-table-name"),
      }
    },
    success: function (data) {
      //get current URL and replace the query parameter for per_page
      const url = new URL(window.location.href);
      url.searchParams.set("page", 1);
      url.searchParams.set("per_page", perPage);
      window.location.href = url
    },
    error: function (xhr, status, error) {
      console.error("Error fetching data:", error);
    }
  });
})

document.getElementById('manage-column-search').addEventListener('input', function () {
  console.log("triggered");
  const searchText = this.value.toLowerCase();
  const wrapper = document.querySelector('[data-section="index-preference-items-wrapper"]');
  const items = wrapper.querySelectorAll("[data-section='index-preference-item']");

  items.forEach(item => {
    const nameDiv = item.querySelector("data-section='index-preference-item-name'");
    const nameText = nameDiv.textContent.toLowerCase();

    if (nameText.includes(searchText) || searchText === '') {
      item.style.display = '';  // show
    } else {
      item.style.display = 'none';  // hide
    }
  });
});