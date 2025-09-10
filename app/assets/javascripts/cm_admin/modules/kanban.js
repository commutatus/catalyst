$(document).on("turbo:load", function () {
  $(".kanban-container").on("scroll", function () {
    const fetchedAll = $(this).attr("data-fetched-all-records");
    if (fetchedAll && fetchedAll == "true") {
      return;
    }
    const scrollTop = $(this).scrollTop();
    const containerHeight = $(this).height();
    const scrollHeight = $(this)[0].scrollHeight;

    if (scrollTop + containerHeight >= scrollHeight - 10) {
      loadMoreKanbanRecords($(this));
    }
  });

  function loadMoreKanbanRecords(element) {
    let query_string = window.location.search;
    let currentPage = 1;
    if (element.length) {
      currentPage = currentPage = element[0].dataset.page;
    }
    let nextPage = parseInt(currentPage) + 1;

    const modelUrl = element.data("model-url");

    if (!modelUrl) {
      return;
    }

    $.ajax(modelUrl + query_string, {
      type: "GET",
      data: {
        page: nextPage,
        per_page: 20,
        view_type: "kanban",
      },
      success: function (data) {
        apply_response_to_board(data.table.data);
        element.attr("data-page", nextPage);
        if (data.table.paging.next_page == false) {
          element.attr("data-fetched-all-records", "true");
        }
      },
      error: function (jqxhr, textStatus, errorThrown) {
        alert("Something went wrong. Please try again later.\n" + errorThrown);
      },
    });
  }

  function apply_response_to_board(json_data) {
    $.each(json_data, function (key, value) {
      $("." + key + " [data-section='kanban-cards']").append(value);
    });
  }
});
