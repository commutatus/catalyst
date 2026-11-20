import * as bootstrap from "bootstrap";
import { time } from "vanilla-calendar-pro";

// Adds time selection to Bootstrap 6's Datepicker for pickers whose vcpOptions set
// `selectionTimeMode`. Bootstrap only bundles the months extension (and overwrites `extensions`),
// and hides single-date pickers on a day click, before a time can be set. Both methods are
// private, so a Bootstrap upgrade that renames one throws here instead of failing silently.
// Written against Bootstrap 6.0.0-alpha.1; spec/cm_admin/datepicker_time_spec.rb fails on other versions.
const prototype = bootstrap.Datepicker.prototype;

function wrap(name, wrapper) {
  const original = prototype[name];
  if (typeof original !== "function") {
    throw new Error(`bootstrap.Datepicker#${name} is missing`);
  }
  prototype[name] = function (...args) {
    return wrapper.call(this, () => original.apply(this, args));
  };
}

if (!prototype.cmAdminTimeExtension) {
  prototype.cmAdminTimeExtension = true;

  wrap("_buildCalendarOptions", function (original) {
    const options = original();
    if (options.selectionTimeMode)
      options.extensions = [...options.extensions, time];
    return options;
  });

  wrap("_maybeHideAfterSelection", function (original) {
    if (!this._config.vcpOptions?.selectionTimeMode) original();
  });
}
