$(document).on("click", '[data-behaviour="manage-column-checkbox"]', function (e) {
  if ($(this).is(":checked")) {
    const columnItem = $(this).closest(".column-item");
    const selectedColumnsList = $(".selected-columns-list");
    columnItem.clone().appendTo(selectedColumnsList);
    columnItem.remove();
    selectedColumnsList.find(".column-item input[type='checkbox']").each(function() {
      const name = $(this).attr("name");
      if (name === "managed_column[hidden_columns][]") {
        $(this).attr("name", "managed_column[enabled_columns][]");
      }
    });
  } else {
    const columnItem = $(this).closest(".column-item");
    const hiddenColumnsList = $(".hidden-columns-list");
    columnItem.clone().prependTo(hiddenColumnsList);
    columnItem.remove();
    hiddenColumnsList.find(".column-item input[type='checkbox']").each(function() {
      const name = $(this).attr("name");
      if (name === "managed_column[enabled_columns][]") {
        $(this).attr("name", "managed_column[hidden_columns][]");
      }
    });
  }
});

$(document).on("change", '[data-behaviour="cm-per-page"]', function (e) {
  const perPage = $(this).val();
  const table_name = $(this).data("table-name");
  $.ajax({
    url: "/cm_admin/" + table_name + "/manage_column",
    type: "POST",
    data: {
      managed_column: {
        per_page: perPage,
        table_name: table_name,
        associated_table_name: $(this).data("associated-table-name"),
      }
    },
    success: function (data) {
      //get current URL and replace the query parameter for per_page
      const url = new URL(window.location.href);
      url.searchParams.set("page", 1);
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
  const wrapper = document.querySelector('.options-wrapper');
  const items = wrapper.querySelectorAll('.column-item');

  items.forEach(item => {
    const nameDiv = item.querySelector('.column-item__name');
    const nameText = nameDiv.textContent.toLowerCase();

    if (nameText.includes(searchText) || searchText === '') {
      item.style.display = '';  // show
    } else {
      item.style.display = 'none';  // hide
    }
  });
});