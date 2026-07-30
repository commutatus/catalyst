$(document).on("turbo:load", function () {
  $(document).on(
    "click",
    '[data-behaviour="manage-column-checkbox"]',
    function (e) {
      const columnItem = $(this).closest(
        "[data-section='cm-index-preference-item']",
      );

      if ($(this).is(":checked")) {
        const visibleselectedColumnsList = $(".visible-columns-list");
        columnItem.appendTo(visibleselectedColumnsList);
        visibleselectedColumnsList
          .find(
            "[data-section='cm-index-preference-item'] input[type='checkbox']",
          )
          .each(function () {
            const name = $(this).attr("name");
            if (name === "cm_index_preference[hidden_columns][]") {
              $(this).attr("name", "cm_index_preference[visible_columns][]");
            }
          });
      } else {
        const hiddenColumnsList = $(".hidden-columns-list");
        columnItem.prependTo(hiddenColumnsList);
        hiddenColumnsList
          .find(
            "[data-section='cm-index-preference-item'] input[type='checkbox']",
          )
          .each(function () {
            const name = $(this).attr("name");
            if (name === "cm_index_preference[visible_columns][]") {
              $(this).attr("name", "cm_index_preference[hidden_columns][]");
            }
          });
      }

      // Toggle visibility of hidden column wrapper
      if (
        $(".hidden-columns-list [data-section='cm-index-preference-item']")
          .length > 0
      ) {
        $(".hidden-columns-wrapper").removeClass("hidden");
      } else {
        $(".hidden-columns-wrapper").addClass("hidden");
      }
    },
  );

  $(document).on("click", '[data-behaviour="cm-per-page"]', function (e) {
    const per_page = $(this).data("per-page");
    const ar_model_name = $(this).data("ar-model-name");
    const route_name = $(this).data("route-name");
    const mount_path = $(this).data("mount-path");
    $.ajax({
      url: mount_path + "/" + route_name + "/cm_index_preference",
      type: "POST",
      data: {
        cm_index_preference: {
          per_page: per_page,
          ar_model_name: ar_model_name,
          associated_ar_model_name: $(this).data("associated-ar-model-name"),
        },
      },
      success: function (data) {
        //get current URL and replace the query parameter for per_page
        const url = new URL(window.location.href);
        url.searchParams.set("page", 1);
        url.searchParams.set("per_page", per_page);
        window.location.href = url;
      },
      error: function (xhr, status, error) {
        console.error("Error fetching data:", error);
      },
    });
  });

  $("#manage-column-search").on("input", function () {
    const searchText = this.value.toLowerCase();
    const wrapper = $('[data-section="cm-index-preference-items-wrapper"]');
    const items = wrapper.find("[data-section='cm-index-preference-item']");

    items.each(function () {
      const nameDiv = $(this).find(
        "[data-section='cm-index-preference-item-name']",
      );
      const nameText = nameDiv.text().toLowerCase();

      if (nameText.includes(searchText) || searchText === "") {
        $(this).show();
      } else {
        $(this).hide();
      }
    });
  });

  $(document).on(
    "click",
    '[data-behaviour="reset-index-preference"]',
    function () {
      $('[data-section="cm-index-preference-manage-view"]').addClass("hidden");
      $('[data-section="cm-index-preference-manage-title"]').addClass("hidden");
      $('[data-section="cm-index-preference-confirm-view"]').removeClass(
        "hidden",
      );
      $('[data-section="cm-index-preference-confirm-title"]').removeClass(
        "hidden",
      );
    },
  );

  $(document).on(
    "click",
    '[data-behaviour="cancel-reset-index-preference"]',
    function () {
      $('[data-section="cm-index-preference-confirm-view"]').addClass("hidden");
      $('[data-section="cm-index-preference-confirm-title"]').addClass(
        "hidden",
      );
      $('[data-section="cm-index-preference-manage-view"]').removeClass(
        "hidden",
      );
      $('[data-section="cm-index-preference-manage-title"]').removeClass(
        "hidden",
      );
    },
  );

  $("#columnActionModal").on("hidden.bs.modal", function () {
    $('[data-section="cm-index-preference-confirm-view"]').addClass("hidden");
    $('[data-section="cm-index-preference-confirm-title"]').addClass("hidden");
    $('[data-section="cm-index-preference-manage-view"]').removeClass("hidden");
    $('[data-section="cm-index-preference-manage-title"]').removeClass(
      "hidden",
    );
  });
});
