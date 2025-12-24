import { handleFetchModalClick } from "cm_admin/modules/custom_action";
import { checkSelectedIds } from "cm_admin/modules/bulk_actions";

var currentRequest = null;

var CmFilter = {
  // Generate or remove elements of the dropdown based on the search value.
  dropdown_search: function (element) {
    if (element.val()) {
      var filter = element.val().toUpperCase();
      var dropdownElements = element
        .parents(":nth(1)")
        .find(".list-area")
        .children();
      for (var i = 0; i < dropdownElements.length; i++) {
        var txtValue = $(dropdownElements[i]).children().text();
        if (txtValue.toUpperCase().indexOf(filter) > -1) {
          $(dropdownElements[i]).css("display", "flex");
        } else {
          $(dropdownElements[i]).css("display", "none");
        }
      }
    } else {
      var dropdownElements = element
        .parents(":nth(1)")
        .find(".list-area")
        .children();
      for (var i = 0; i < dropdownElements.length; i++) {
        $(dropdownElements[i]).css("display", "flex");
      }
    }
  },
};

// Main method which will structure the existing filter values with the newly
// applied filter. Send and receive the value from the backend.
var getFilteredData = function (
  filterType,
  filterValue,
  filterColumn = null,
  sortData = null
) {
  let sortColumn = $('[data-behaviour="sort-column"]').val();
  let sortDirection = $('[data-behaviour="sort-direction"]:checked').val();
  let sortDatatype = $('[data-behaviour="sort-column"] option:selected').data(
    "sortDatatype"
  );

  var url = window.location.pathname;

  // Based on the value changed for recent filter generate the filterParams hash
  var filterParams = {};
  if (filterColumn) {
    filterParams[filterType] = {};
    filterParams[filterType][filterColumn] = filterValue;
  } else {
    if (filterType) filterParams[filterType] = filterValue;
  }

  // page params is reinitialized to 1 when any new filter value is applied so
  // that it won't throw the error when the user doesn't have sufficent data
  // to display on the table.
  var queryString = {
    filters: filterParams,
    sort_column: sortColumn,
    sort_direction: sortDirection,
    sort_datatype: sortDatatype,
    page: 1,
  };

  // Generate the queryString by concatenating the filterParams and
  // searchParams that are already applied, if searchParams are present.
  var searchParams = window.location.search;
  var searchParamsHash = getParamsAsObject(searchParams);
  if (Object.keys(searchParamsHash).length > 0) {
    // Delete the previous applied value for multi_select filter from the
    // searchParams as altering the array with new and old value will create
    // more complicated logic. The new value is passed and structured in
    // filterParams and will be concadinated with the searchParams post deletion
    if (filterType == "multi_select") {
      searchParams = getParamsAsObject(searchParams);
      if (
        searchParams["filters"] &&
        searchParams["filters"][filterType] !== undefined
      ) {
        delete searchParams["filters"][filterType][filterColumn];
      }
      searchParams = jQuery.param(searchParams);
    }
    filterParams = jQuery.param(queryString);
    var availableParams = searchParams + "&" + filterParams;
    var queryString = getParamsAsObject(availableParams);
  }

  if (filterColumn) {
    const filterChip = $(`[data-db-column="${filterColumn}"]`);
    const filterName = filterChip.find(".filter-name");

    if (isValueEmpty(filterValue)) {
      if (!filterName.data("appended")) {
        filterName.html(`${filterName.text()} is `);
        filterName.data("appended", true);
      }
    } else {
      filterName.html(filterName.text().replace(/\s*is $/, ""));
      filterName.data("appended", false);
    }
  }

  return (currentRequest = $.ajax(url, {
    type: "GET",
    data: queryString,
    beforeSend: function () {
      if (currentRequest !== null) {
        currentRequest.abort();
      }
    },
    success: function (data) {
      if ($("#view_type").val() == "kanban") {
        delete queryString["page"];
      }
      var queryParam = jQuery.param(queryString);
      window.history.pushState("", "", url + "?" + queryParam);
      if ($("#view_type").val() == "kanban") {
        $.each(data.table.data, function (key, value) {
          $("." + key + " .cards").html(value);
        });
        $(".kanban-list .counter").html(0);
        $.each(data.table.column_count, function (key, value) {
          $("." + key + " .counter").html(value);
        });
        $(".kanban-container").attr("data-fetched-all-records", false);
        $(".kanban-container").attr("data-page", 1);

        var params = getParamsAsObject(window.location.search);
        var sortColumn = params.sort_column;
        var sortDirection = params.sort_direction;
        var sortButton = $('[data-behaviour="sort-button-toggle"]');
        var iconSpan = sortButton.find('[data-behaviour="sort-column-icon"]');
        var select = $('[data-behaviour="sort-column"]');
        var displayName = "Sort";

        if (sortColumn && select.length) {
          var selectedOption = select.find(
            'option[value="' + sortColumn + '"]'
          );
          displayName = selectedOption.data("displayName") || displayName;
        }

        if (sortButton.length) {
          if (sortColumn) {
            if (iconSpan.length) {
              const iconClassMap = {
                asc: "fa-duotone fa-solid fa-arrow-up-short-wide",
                desc: "fa-duotone fa-solid fa-arrow-down-short-wide",
                none: "fa-solid fa-arrow-down-arrow-up",
              };
              const removeClasses = Object.values(iconClassMap).join(" ");
              if (sortDirection === "asc" || sortDirection === "desc") {
                iconSpan
                  .find("svg")
                  .removeClass(removeClasses)
                  .addClass(iconClassMap[sortDirection]);
              }
            }
            sortButton
              .contents()
              .filter(function () {
                return this.nodeType === 3;
              })
              .remove();
            sortButton.append(document.createTextNode(displayName));
          } else {
            if (iconSpan.length) {
              iconSpan
                .find("svg")
                .removeClass(`${iconClassMap["asc"]} ${iconClassMap["desc"]}`)
                .addClass(conClassMap["none"]);
            }
            sortButton
              .contents()
              .filter(function () {
                return this.nodeType === 3;
              })
              .remove();
            sortButton.append(document.createTextNode("Sort"));
          }
        }
      } else {
        const indexContainer = $(".cm-index-page__table-container");
        const dashboardContainer = $(".cm-dashboard-page__content-container");
        if (indexContainer.length) {
          indexContainer.html(data);
        } else if (dashboardContainer.length) {
          dashboardContainer.html(data);
          // Execute inline scripts that rails_charts generates
          // jQuery's .html() doesn't execute inline scripts automatically
          dashboardContainer.find('script').each(function() {
            var scriptContent = $(this).html();
            if (scriptContent) {
              try {
                eval(scriptContent);
              } catch (e) {
                console.error('Error executing chart script:', e);
              }
            }
          });
          window.dispatchEvent(new Event('turbo:load'));
        }
      }
      if (sortData) {
        const dropdownElement = document.querySelector(
          '[data-behaviour="sort-button-toggle"]'
        );
        if (dropdownElement) {
          const dropdown = new bootstrap.Dropdown(dropdownElement);
          dropdown.show();
        }
      }
      handleFetchModalClick();
      checkSelectedIds();
    },
    error: function (jqxhr, textStatus, errorThrown) {
      console.log(errorThrown, textStatus);
    },
  }));
};

const isValueEmpty = function (value) {
  return (
    value !== undefined &&
    value !== null &&
    value !== "" &&
    (!Array.isArray(value) || value.length !== 0)
  );
};

$(document).on("change", '[data-behaviour="filter"]', function (e) {
  var filterType = $(this).data("filter-type");
  var filterColumn = $(this).data("db-column");
  var filterValue;
  var displayValue;

  if (filterType == "range") {
    var rangeContainer = $(this).closest(".range-container");
    var rangeInputs = rangeContainer.find('input[type="number"]');
    filterValue = $(rangeInputs[0]).val() + " to " + $(rangeInputs[1]).val();
    displayValue = filterValue;
  } else if (filterType == "date") {
    var dateValue = $(this).val();
    displayValue = dateValue;
    if (dateValue) {
      var dates = dateValue.split(' to ');
      var formattedDates = dates.map(function(dateStr) {
        var date = new Date(dateStr);
        return !isNaN(date) ? date.toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' }) : dateStr;
      });
      displayValue = formattedDates.join(' to ');
    }
    var hiddenInput = $(this).siblings('input[type="hidden"]');
    filterValue = hiddenInput.val() || dateValue;
  } else {
    filterValue = $(this).val();
    displayValue = filterValue;
  }

  var filterChipContainer = $(this)
    .closest(".position-relative")
    .find(".filter-chip");

  filterChipContainer.find("span:not(.filter-name)").text(displayValue);

  var removeIcon = filterChipContainer.find(".filter-chip-remove");
  filterValue
    ? removeIcon.removeClass("hidden")
    : removeIcon.addClass("hidden");

  unhideClearFilterBtn(filterValue);
  getFilteredData(filterType, filterValue, filterColumn);
});

$(document).on("keyup", '[data-behaviour="input-search"]', function (e) {
  e.stopPropagation();

  var searchValue = $(this).val();
  unhideClearFilterBtn(searchValue);
  getFilteredData("search", searchValue);
});

$(document).on("click", '[data-behaviour="filter-option"]', function (e) {
  var filterType = $(this).data("filter-type");
  var filterColumn = $(this).data("db-column");

  // Clear the search value post selection and regenerate the dropdown elements.
  var searchInputElement = $(this)
    .parents(":nth(1)")
    .children(":first")
    .children();
  searchInputElement.val("");
  CmFilter.dropdown_search(searchInputElement);

  unhideFilter(filterType, filterColumn);
});

var unhideFilter = function (filterType, filterColumn) {
  var filterInputElement = $(
    '[data-behaviour="filter-input"][data-filter-type=' +
      filterType +
      "][data-db-column=" +
      filterColumn +
      "]"
  );

  filterInputElement.parent().removeClass("hidden");
  filterInputElement.click();
};

// Search inside the dropdowns
$(document).on(
  "keyup",
  '[data-behaviour="dropdown-filter-search"]',
  function (e) {
    CmFilter.dropdown_search($(this));
  }
);

// Method to decode the encoded nested and/or complex hash and convert it to
// object that is used for filters while sending the data to the backend.
var getParamsAsObject = function (query) {
  query = query.substring(query.indexOf("?") + 1);

  var re = /([^&=]+)=?([^&]*)/g;
  var decodeRE = /\+/g;

  var decode = function (str) {
    return decodeURIComponent(str.replace(decodeRE, " "));
  };

  var params = {},
    e;
  while ((e = re.exec(query))) {
    var k = decode(e[1]),
      v = decode(e[2]);
    if (k.substring(k.length - 2) === "[]") {
      k = k.substring(0, k.length - 2);
      (params[k] || (params[k] = [])).push(v);
    } else params[k] = v;
  }

  var assign = function (obj, keyPath, value) {
    var lastKeyIndex = keyPath.length - 1;
    for (var i = 0; i < lastKeyIndex; ++i) {
      var key = keyPath[i];
      if (!(key in obj)) obj[key] = {};
      obj = obj[key];
    }
    obj[keyPath[lastKeyIndex]] = value;
  };

  for (var prop in params) {
    var structure = prop.split("[");
    if (structure.length > 1) {
      var levels = [];
      structure.forEach(function (item, i) {
        var key = item.replace(/[?[\]\\ ]/g, "");
        levels.push(key);
      });
      assign(params, levels, params[prop]);
      delete params[prop];
    }
  }
  return params;
};

$(document).on("click", '[data-behaviour="filter-input"]', function (e) {
  var filterType = $(this).data("filter-type");
  var filterColumn = $(this).data("db-column");

  var filterElement = $(
    '[data-behaviour="filter"][data-filter-type=' +
      filterType +
      "][data-db-column=" +
      filterColumn +
      "]"
  );

  if (filterType == "date") {
    filterElement.click();
  }
});

// Remove all the applied filters and reload the page
$(document).on("click", ".clear-btn", function (e) {
  window.location.href = window.location.pathname + "?clear_filters=true";
});

var unhideClearFilterBtn = function (filterValue) {
  if (isValueEmpty(filterValue)) {
    $(".clear-btn").removeClass("hidden");
  }
};

$(document).on(
  "click",
  '[data-behaviour="select-option"] [data-behaviour="multi-select-filter-checkbox"]',
  function (e) {
    $(this).prop("checked", !$(this).prop("checked"));
  }
);
// Selecting options for single and multi select filters
$(document).on("click", '[data-behaviour="select-option"]', function (e) {
  var filterType = $(this).data("filter-type");
  var filterColumn = $(this).data("db-column");

  if (filterType == "single_select") {
    var filterValue = $(this).data("value");
    var filterText = $(this).text();
    if (!this.classList.contains("selected")) {
      if (this.parentNode.querySelector(".list-item.selected") != null) {
        this.parentNode
          .querySelector(".list-item.selected")
          .classList.remove("selected");
      }
      $(this).addClass("selected");
    }

    $(this)
      .parents(":nth(4)")
      .children(":first")
      .children(":nth(1)")
      .text(filterText);
    $(this)
      .parents(":nth(4)")
      .children(":first")
      .children(":last")
      .removeClass("hidden");

    // Clear the search value post selection and regenerate the dropdown elements.
    var searchInputElement = $(this)
      .parents(":nth(1)")
      .children(":first")
      .children();
    searchInputElement.val("");
    CmFilter.dropdown_search(searchInputElement);

    unhideClearFilterBtn(filterValue);
    getFilteredData(filterType, filterValue, filterColumn);
  } else if (filterType == "multi_select") {
    var parentChip = $(this).parent().siblings(":first");
    var checkboxElement = $(this).find(
      '[data-behaviour="multi-select-filter-checkbox"]'
    );
    checkboxElement.prop("checked", !checkboxElement.prop("checked"));
    var checkedCount = $(this)
      .parent()
      .find('[data-behaviour="multi-select-filter-checkbox"]')
      .filter(":checked").length;
    var filterValue = [];
    var filterValueText = [];
    if (checkboxElement.prop("checked")) {
      var chip = $('<div class="chip"></div>');
      var firstSpan = $("<span></span>").text($(this).text());
      var secondSpan = $(
        '<span data-behaviour="selected-chip"><i class="fa fa-times"></i></span>'
      );
      parentChip.prepend(chip.append(firstSpan).append(secondSpan));
    } else {
      var chipElement = parentChip.find(".chip");
      for (var i = 0; i < chipElement.length; i++) {
        if ($(chipElement[i]).text() == $(this).text()) {
          $(chipElement[i]).remove();
          break;
        }
      }
    }
    $(this)
      .parent()
      .find('[data-behaviour="multi-select-filter-checkbox"]')
      .filter(":checked")
      .each(function () {
        filterValue.push($(this).parent().data("value"));
        filterValueText.push($(this).parent().text());
      });

    if (checkedCount > 0) {
      parentChip.addClass("active");
      $(this).parents(":nth(1)").children(":last").addClass("active");
    } else {
      parentChip.removeClass("active");
      $(this).parents(":nth(1)").children(":last").removeClass("active");
    }
    // Truncate filter value logic
    var truncatedFilterValue = filterValueText[0];
    if (filterValue.length > 1) {
      truncatedFilterValue += " + " + (filterValue.length - 1);
    }
    // Update the filter input element with the truncated value
    var filterInputElement = $(this).parents(":nth(4)").children(":first");
    if (filterValue.length > 0) {
      filterInputElement.children(":nth(1)").text(truncatedFilterValue);
      filterInputElement.children(":last").removeClass("hidden");
    } else {
      filterInputElement.children(":nth(1)").text("");
      filterInputElement.children(":last").addClass("hidden");
    }
    // Clear the search value post selection and regenerate the dropdown elements.
    var searchInputElement = $(this)
      .parents(":nth(1)")
      .children(":first")
      .children(":last");
    searchInputElement.val("");
    CmFilter.dropdown_search(searchInputElement);
    unhideClearFilterBtn(filterValue);
    getFilteredData(filterType, filterValue, filterColumn);
  }
});

// Remove single applied filter.
$(document).on("click", ".filter-chip-remove", function (e) {
  var url = window.location.pathname;
  var filterType = $(this).parent().data("filter-type");
  var filterColumn = $(this).parent().data("db-column");

  var searchParams = window.location.search;
  if (searchParams.length > 0) {
    var queryString = getParamsAsObject(searchParams);
    if (queryString["filters"][filterType] != undefined) {
      delete queryString["filters"][filterType][filterColumn];
      var queryParam = jQuery.param(queryString);
      window.history.pushState("", "", url + "?" + queryParam);
      window.location.reload();
      checkSelectedIds();
    }
  }
});

$(document).on("click", '[data-behaviour="selected-chip"]', function (e) {
  var filterType = $(this)
    .parents(":nth(5)")
    .find(".filter-chip")
    .data("filter-type");
  var filterColumn = $(this)
    .parents(":nth(5)")
    .find(".filter-chip")
    .data("db-column");
  var filterValue = [];
  var filterValueText = $(this).siblings().text();
  var selectElement = $(
    '[data-behaviour="select-option"][data-filter-type=' +
      filterType +
      "][data-db-column=" +
      filterColumn +
      "]"
  );
  $(this).parent().remove();
  for (var i = 0; i < selectElement.length; i++) {
    if ($(selectElement[i]).text() == filterValueText) {
      var checkboxElement = $(selectElement[i]).find(
        '[data-behaviour="multi-select-filter-checkbox"]'
      );
      checkboxElement.prop("checked", false); // Uncheck the box
      break;
    }
  }
  selectElement
    .find('[data-behaviour="multi-select-filter-checkbox"]')
    .filter(":checked")
    .each(function () {
      filterValue.push($(this).parent().data("value"));
    });
  var checkedCount = selectElement
    .find('[data-behaviour="multi-select-filter-checkbox"]')
    .filter(":checked").length;
  if (checkedCount < 1) {
    selectElement.parent().siblings(":first").removeClass("active");
    selectElement.parent().siblings(":last").removeClass("active");
  }
  unhideClearFilterBtn(filterValue);
  getFilteredData(filterType, filterValue, filterColumn);
});

$(document).on(
  "change",
  '[data-behaviour="sort-column"], [data-behaviour="sort-direction"]',
  function (e) {
    getFilteredData(null, null, null, true);
  }
);

$(document).on("click", '[data-behaviour="reset-sort"]', function (e) {
  let url = window.location.pathname;
  let queryString = getParamsAsObject(window.location.search);
  delete queryString["sort_column"];
  delete queryString["sort_direction"];
  let queryParam = jQuery.param(queryString);
  $.ajax({
    type: "POST",
    url: url + "/reset_sort_columns",
    success: function (data) {
      window.history.pushState("", "", url + "?" + queryParam);
      window.location.reload();
      checkSelectedIds();
    },
    error: function (jqxhr, textStatus, errorThrown) {
      console.log(errorThrown, textStatus);
    },
  });
});

$(document).on(
  "click",
  '[data-behaviour="multi-select-filter-apply"]',
  function (e) {
    $(this).parent();
    $(this)
      .closest('[data-behaviour="multi-select-filter-dropdown"]')
      .removeClass("show");
    $(this)
      .closest('[data-behaviour="multi-select-filter-wrapper"]')
      .find('[data-behaviour="filter-input"]')
      .removeClass("show");
  }
);

$(document).on(
  "click",
  '[data-behaviour="multi-select-filter-clear"]',
  function (e) {
    const dropdown = $(this).closest(
      '[data-behaviour="multi-select-filter-dropdown"]'
    );

    const filterInputElement = $(this).parents(":nth(4)").children(":first");
    filterInputElement.children(":nth(1)").text("");

    const checkboxes = dropdown.find(
      '[data-behaviour="multi-select-filter-checkbox"]:checked'
    );
    checkboxes.each(function () {
      this.checked = false;
    });

    const chips = dropdown.find(".chip");
    chips.each(function () {
      $(this).remove();
    });

    const chipsArea = dropdown.find(
      '[data-behaviour="multi-select-filter-chips-area"]'
    );
    chipsArea.removeClass("active");

    const filter_element = dropdown.prev();
    const db_column = filter_element.attr("data-db-column");
    getFilteredData(filter_element.attr("data-filter-type"), [], db_column);
  }
);

const initializeFilterLabels = function (filterParams) {
  Object.keys(filterParams).forEach((filterType) => {
    const filterObj = filterParams[filterType];
    Object.keys(filterObj).forEach((filterColumn) => {
      const filterChip = $(`[data-db-column="${filterColumn}"]`);
      const filterName = filterChip.find(".filter-name");

      // Append "is" to indicate active filter
      if (filterName.length && !filterName.text().endsWith("is")) {
        filterName.html(`${filterName.text()} is `);
        filterName.data("appended", true);
      }
    });
  });
};

$(document).ready(function () {
  const initialFilterParams = getParamsAsObject(window.location.search);

  initializeFilterLabels(initialFilterParams.filters || {});
  if ($("div.cm-index-page").length > 0) return checkSelectedIds();
});

$(document).ready(function () {
  const chipsAreas = document.querySelectorAll(
    '[data-behaviour="multi-select-filter-chips-area"]'
  );
  chipsAreas.forEach(function (chipsArea) {
    chipsArea.classList.add("active");
  });
});
