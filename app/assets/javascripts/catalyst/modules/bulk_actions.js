let lastCheckedCheckbox = null;

function toggleBulkActionSection() {
  const isChecked =
    $('[data-behaviour="bulk-action-checkbox"]:checked').length > 0;
  $('[data-section="ct-bulk-action"]').toggleClass("hidden", !isChecked);
}

function updateSelectedCount(count) {
  $('[data-section="ct-selected-count"]').toggleClass("hidden", count === 0);
  $('[data-behaviour="selected-count-number"]').text(count);
}

function setSelectedIds() {
  const selectedIds = $('[data-behaviour="bulk-action-checkbox"]:checked')
    .map(function () {
      return $(this).data("ar-object-id");
    })
    .get();

  const url = new URL(window.location.href);

  if (selectedIds.length > 0) {
    url.searchParams.set("selected_ids", selectedIds.join(","));
    $('[data-section="ct-bulk-action"]').removeClass("hidden");
  } else {
    url.searchParams.delete("selected_ids");
    $('[data-section="ct-bulk-action"]').addClass("hidden");
  }

  window.history.replaceState({}, "", url.toString());
  updateSelectedCount(selectedIds.length);
  updateBulkActionForm(selectedIds);
}

function updateBulkActionForm(selectedIds) {
  const bulkActionForm = '[data-section="ct-bulk-action"] form';

  $(bulkActionForm).each(function () {
    let input = $(this).find('[name="selected_ids"]');
    if (input.length === 0) {
      input = $("<input>")
        .attr({
          type: "hidden",
          name: "selected_ids",
          "data-unsaved-changes-ignore": "",
        })
        .appendTo(this);
    }
    input.val(selectedIds.join(","));
  });
}

export function checkSelectedIds() {
  const urlParams = new URLSearchParams(window.location.search);
  const selectedIds = urlParams.get("selected_ids")
    ? urlParams.get("selected_ids").split(",")
    : [];

  $('[data-behaviour="bulk-action-checkbox"]').prop("checked", false);
  $('[data-behaviour="bulk-action-select-all"]').prop("checked", false);

  if (selectedIds.length) {
    selectedIds.forEach((id) => {
      $(
        `[data-behaviour="bulk-action-checkbox"][data-ar-object-id="${id}"]`,
      ).prop("checked", true);
    });
    if (
      selectedIds.length === $('[data-behaviour="bulk-action-checkbox"]').length
    ) {
      $('[data-behaviour="bulk-action-select-all"]').prop("checked", true);
    }
  } else {
    urlParams.delete("selected_ids");
    window.history.replaceState(
      {},
      "",
      `${window.location.pathname}?${urlParams.toString()}`,
    );
  }

  setSelectedIds();
}

$(document).on("turbo:load", () => {
  lastCheckedCheckbox = null;
  if ($("div.ct-index-page").length > 0) return checkSelectedIds();
});

$(document).on(
  "click",
  '[data-behaviour="bulk-action-checkbox"]',
  function (e) {
    const allCheckboxes = $(
      '[data-behaviour="bulk-action-checkbox"]',
    ).toArray();

    if (e.shiftKey && lastCheckedCheckbox && lastCheckedCheckbox !== this) {
      const currentIndex = allCheckboxes.indexOf(this);
      const lastIndex = allCheckboxes.indexOf(lastCheckedCheckbox);
      const start = Math.min(currentIndex, lastIndex);
      const end = Math.max(currentIndex, lastIndex);
      const isChecked = $(this).is(":checked");

      for (let i = start; i <= end; i++) {
        $(allCheckboxes[i]).prop("checked", isChecked);
      }
    }

    lastCheckedCheckbox = this;
    setSelectedIds();
  },
);

$(document).on(
  "click",
  '[data-behaviour="bulk-action-select-all"]',
  function () {
    const isChecked = $(this).is(":checked");
    $('[data-behaviour="bulk-action-checkbox"]').prop("checked", isChecked);
    lastCheckedCheckbox = null;
    toggleBulkActionSection();
    setSelectedIds();
  },
);
