import { checkSelectedIds } from "cm_admin/modules/bulk_actions";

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
  }
};

var getFilterFrameName = function () {
  const isDashboard = $(".cm-dashboard-page").length > 0;
  const isAssociatedTab = $("turbo-frame#associated_records").length > 0;
  
  if (isDashboard) return "dashboard_records";
  if (isAssociatedTab) return "associated_records";
  return "index_records";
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
    page: 1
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
        if (!filterName.text().includes(" is ")) {
          filterName.html(`${filterName.text()} is `);
          filterName.data("appended", true);
        }
      }
    } else {
      filterName.html(filterName.text().replace(/\s*is $/, ""));
      filterName.data("appended", false);
    }
  }

  let sortButton = $('[data-behaviour="sort-button-toggle"]');
  let iconSpan = sortButton.find('[data-behaviour="sort-column-icon"]');
  let select = $('[data-behaviour="sort-column"]');
  let displayName = "Sort";

  if (select.length) {
    let selectedOption = select.find('option[value="' + sortColumn + '"]');
    displayName = selectedOption.data("display-name") || displayName;
  }
  let iconClassMap = {
    asc: "fa-duotone fa-solid fa-arrow-up-short-wide",
    desc: "fa-duotone fa-solid fa-arrow-down-short-wide",
    none: "fa-solid fa-arrow-down-arrow-up"
  };

  if (sortButton.length) {
    if (sortColumn) {
      if (iconSpan.length) {
        let removeClasses = Object.values(iconClassMap).join(" ");
        if (sortDirection === "asc" || sortDirection === "desc") {
          iconSpan
            .find("svg")
            .removeClass(removeClasses)
            .addClass(iconClassMap[sortDirection]);
        }
      }
      $(".sort-column-label").html(displayName);
    } else {
      if (iconSpan.length) {
        iconSpan
          .find("svg")
          .removeClass(`${iconClassMap["asc"]} ${iconClassMap["desc"]}`)
          .addClass(iconClassMap["none"]);
      }
      $(".sort-column-label").html("");
      sortButton.append(document.createTextNode("Sort"));
    }
  }

  const queryParams = jQuery.param(queryString);
  const filterUrl = url + "?" + queryParams;  
  const frameName = getFilterFrameName();
  Turbo.visit(filterUrl, { frame: frameName });
  window.history.pushState({}, "", filterUrl);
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
      var dates = dateValue.split(" to ");
      if (dates.length !== 2) return; // Require From and To date to refresh page
      var formattedDates = dates.map(function (dateStr) {
        var date = new Date(dateStr);
        return !isNaN(date)
          ? date.toLocaleDateString("en-US", {
              month: "short",
              day: "numeric",
              year: "numeric"
            })
          : dateStr;
      });
      displayValue = formattedDates.join(" to ");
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
  e.preventDefault();
  var newUrl = window.location.pathname + "?clear_filters=true";  
  Turbo.visit(newUrl);
  window.history.pushState({}, "", newUrl);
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
    e.stopPropagation();
    $(this).prop("checked", !$(this).prop("checked"));
    
    var parentOption = $(this).parent();
    var filterValue = parentOption.data("value");
    
    if (filterValue === "cm_select_all") {
      var isChecked = $(this).prop("checked");
      var allCheckboxes = parentOption.parent().find('[data-behaviour="multi-select-filter-checkbox"]');
      var selectAllCheckbox = allCheckboxes.filter(function() {
        return $(this).parent().data("value") === "cm_select_all";
      });
      
      var otherCheckboxes = allCheckboxes.not(selectAllCheckbox);
      
      otherCheckboxes.each(function() {
        $(this).prop("checked", isChecked);
      });
      
      parentOption.trigger("click");
      return;
    }
    
    var allCheckboxes = parentOption.parent().find('[data-behaviour="multi-select-filter-checkbox"]');
    var selectAllCheckbox = allCheckboxes.filter(function() {
      return $(this).parent().data("value") === "cm_select_all";
    });
    var otherCheckboxes = allCheckboxes.not(selectAllCheckbox);
    
    var allChecked = otherCheckboxes.length > 0 && otherCheckboxes.filter(":checked").length === otherCheckboxes.length;
    var noneChecked = otherCheckboxes.filter(":checked").length === 0;
    
    if (allChecked) {
      selectAllCheckbox.prop("checked", true);
      selectAllCheckbox.prop("indeterminate", false);
    } else if (noneChecked) {
      selectAllCheckbox.prop("checked", false);
      selectAllCheckbox.prop("indeterminate", false);
    } else {
      selectAllCheckbox.prop("checked", false);
      selectAllCheckbox.prop("indeterminate", true);
    }
    
    var parentOption = $(this).parent();
    var filterValue = parentOption.data("value");
    
    if (filterValue === "cm_select_all") {
      var isChecked = $(this).prop("checked");
      var allCheckboxes = parentOption.parent().find('[data-behaviour="multi-select-filter-checkbox"]');
      var selectAllCheckbox = allCheckboxes.filter(function() {
        return $(this).parent().data("value") === "cm_select_all";
      });
      
      var otherCheckboxes = allCheckboxes.not(selectAllCheckbox);
      
      otherCheckboxes.each(function() {
        $(this).prop("checked", isChecked);
      });
      
      var allChecked = otherCheckboxes.length > 0 && otherCheckboxes.filter(":checked").length === otherCheckboxes.length;
      var noneChecked = otherCheckboxes.filter(":checked").length === 0;
      
      if (allChecked) {
        selectAllCheckbox.prop("checked", true);
        selectAllCheckbox.prop("indeterminate", false);
      } else if (noneChecked) {
        selectAllCheckbox.prop("checked", false);
        selectAllCheckbox.prop("indeterminate", false);
      } else {
        selectAllCheckbox.prop("checked", false);
        selectAllCheckbox.prop("indeterminate", true);
      }
    }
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
    var filterValue = $(this).data("value");
    
    if (filterValue === "cm_select_all") {
      var checkboxElement = $(this).find('[data-behaviour="multi-select-filter-checkbox"]');
      var isChecked = !checkboxElement.prop("checked");
      checkboxElement.prop("checked", isChecked);
      
      var allCheckboxes = $(this).parent().find('[data-behaviour="multi-select-filter-checkbox"]');
      var selectAllCheckbox = allCheckboxes.filter(function() {
        return $(this).parent().data("value") === "cm_select_all";
      });
      
      var otherCheckboxes = allCheckboxes.not(selectAllCheckbox);
      
      otherCheckboxes.each(function() {
        $(this).prop("checked", isChecked);
      });
      
      parentChip.find(".chip").remove();
      
      var filterValueArray = [];
      var filterValueText = [];
      
      if (isChecked) {
        otherCheckboxes.filter(":checked").each(function() {
          var chip = $('<div class="chip"></div>');
          var firstSpan = $("<span></span>").text($(this).parent().text().trim());
          var secondSpan = $(
            '<span data-behaviour="selected-chip"><i class="fa fa-times"></i></span>'
          );
          parentChip.prepend(chip.append(firstSpan).append(secondSpan));
          
          var parentValue = $(this).parent().data("value");
          if (parentValue !== "cm_select_all") {
            filterValueArray.push(parentValue);
            filterValueText.push($(this).parent().text().trim());
          }
        });
      }
      
      var truncatedFilterValue = filterValueText[0] || "";
      if (filterValueArray.length > 1) {
        truncatedFilterValue += " + " + (filterValueArray.length - 1);
      }
      
      var filterInputElement = $(this).parents(":nth(4)").children(":first");
      if (filterValueArray.length > 0) {
        filterInputElement.children(":nth(1)").text(truncatedFilterValue);
        filterInputElement.children(":last").removeClass("hidden");
        parentChip.addClass("active");
        $(this).parent().siblings(":last").addClass("active");
      } else {
        filterInputElement.children(":nth(1)").text("");
        filterInputElement.children(":last").addClass("hidden");
        parentChip.removeClass("active");
        $(this).parent().siblings(":last").removeClass("active");
      }
      
      return;
    }
    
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
        var parentValue = $(this).parent().data("value");
        if (parentValue !== "cm_select_all") {
          filterValue.push(parentValue);
        filterValueText.push($(this).parent().text());
        }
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
  }
});

// Remove single applied filter.
$(document).on("click", ".filter-chip-remove", function (e) {
  e.preventDefault();
  var url = window.location.pathname;
  var filterType = $(this).parent().data("filter-type");
  var filterColumn = $(this).parent().data("db-column");

  var searchParams = window.location.search;
  if (searchParams.length > 0) {
    var queryString = getParamsAsObject(searchParams);
    if (queryString["filters"][filterType] != undefined) {
      delete queryString["filters"][filterType][filterColumn];
      var queryParam = jQuery.param(queryString);
      var newUrl = url + "?" + queryParam;      
      Turbo.visit(newUrl);
      window.history.pushState({}, "", newUrl);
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
      var parentValue = $(this).parent().data("value");
      if (parentValue !== "cm_select_all") {
        filterValue.push(parentValue);
      }
    });
  var checkedCount = selectElement
    .find('[data-behaviour="multi-select-filter-checkbox"]')
    .filter(":checked").length;
  
  var selectAllCheckbox = selectElement.find('[data-behaviour="multi-select-filter-checkbox"]').filter(function() {
    return $(this).parent().data("value") === "cm_select_all";
  });
  var otherCheckboxes = selectElement.find('[data-behaviour="multi-select-filter-checkbox"]').not(selectAllCheckbox);
  
  var allChecked = otherCheckboxes.length > 0 && otherCheckboxes.filter(":checked").length === otherCheckboxes.length;
  var noneChecked = otherCheckboxes.filter(":checked").length === 0;
  
  if (allChecked) {
    selectAllCheckbox.prop("checked", true);
    selectAllCheckbox.prop("indeterminate", false);
  } else if (noneChecked) {
    selectAllCheckbox.prop("checked", false);
    selectAllCheckbox.prop("indeterminate", false);
  } else {
    selectAllCheckbox.prop("checked", false);
    selectAllCheckbox.prop("indeterminate", true);
  }
  
  if (checkedCount < 1) {
    selectElement.parent().siblings(":first").removeClass("active");
    selectElement.parent().siblings(":last").removeClass("active");
  }
  
  var filterValueTextArray = [];
  selectElement
    .find('[data-behaviour="multi-select-filter-checkbox"]')
    .filter(":checked")
    .each(function () {
      filterValueTextArray.push($(this).parent().text());
    });
  
  var filterInputElement = selectElement.parents(":nth(4)").children(":first");
  if (filterValue.length > 0) {
    var truncatedFilterValue = filterValueTextArray[0];
    if (filterValue.length > 1) {
      truncatedFilterValue += " + " + (filterValue.length - 1);
    }
    filterInputElement.children(":nth(1)").text(truncatedFilterValue);
    filterInputElement.children(":last").removeClass("hidden");
  } else {
    filterInputElement.children(":nth(1)").text("");
    filterInputElement.children(":last").addClass("hidden");
  }
  
  if (filterValue.length > 0) {
    getFilteredData(filterType, filterValue, filterColumn);
  } else {
    getFilteredData(filterType, [], filterColumn);
  }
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
  const isAssociatedTab = $("turbo-frame#associated_records").length > 0;

  if (isAssociatedTab) {
    const resetUrl = url + (queryParam ? "?" + queryParam : "");
    Turbo.visit(resetUrl, { frame: "associated_records" });
    window.history.pushState("", "", resetUrl);
    checkSelectedIds();
  } else {
    fetch(url + "/reset_sort_columns", {
      method: "POST",
      headers: {
        "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content || "",
        "Accept": "application/json"
      }
    })
    .then(response => {
      if (!response.ok) throw new Error(response.statusText);
      window.history.pushState("", "", url + "?" + queryParam);
      window.location.reload();
      checkSelectedIds();
    })
    .catch(error => console.log(error));
  }
});

$(document).on(
  "click",
  '[data-behaviour="multi-select-filter-apply"]',
  function (e) {
    const dropdown = $(this).closest(
      '[data-behaviour="multi-select-filter-dropdown"]'
    );
    
    var filterValue = [];
    dropdown.find('[data-behaviour="multi-select-filter-checkbox"]:checked').each(function () {
      var parentValue = $(this).parent().data("value");
      if (parentValue !== "cm_select_all") {
        filterValue.push(parentValue);
      }
    });
    
    const filter_element = dropdown.prev();
    const db_column = filter_element.attr("data-db-column");
    
    unhideClearFilterBtn(filterValue);
    getFilteredData("multi_select", filterValue, db_column);
    
    $(this).closest('[data-behaviour="multi-select-filter-dropdown"]').removeClass("show");
    $(this).closest('[data-behaviour="multi-select-filter-wrapper"]').find('[data-behaviour="filter-input"]').removeClass("show");
  }
);

$(document).on("hidden.bs.dropdown", '[data-behaviour="multi-select-filter-dropdown"]', function (e) {
  const dropdown = $(this);
  
  var filterValue = [];
  dropdown.find('[data-behaviour="multi-select-filter-checkbox"]:checked').each(function () {
    var parentValue = $(this).parent().data("value");
    if (parentValue !== "cm_select_all") {
      filterValue.push(parentValue);
    }
  });
  
  const filter_element = dropdown.prev();
  const db_column = filter_element.attr("data-db-column");
  
  unhideClearFilterBtn(filterValue);
  getFilteredData("multi_select", filterValue, db_column);
});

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

    const selectAllCheckbox = dropdown.find(
      '[data-behaviour="multi-select-filter-checkbox"]').filter(function() {
        return $(this).parent().data("value") === "cm_select_all";
      }
    );
    selectAllCheckbox.prop("indeterminate", false);

    const chips = dropdown.find(".chip");
    chips.each(function () {
      $(this).remove();
    });

    const chipsArea = dropdown.find(
      '[data-behaviour="multi-select-filter-chips-area"]'
    );
    chipsArea.removeClass("active");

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
