// Import and register all your controllers from the importmap via controllers/**/*_controller
import { eagerLoadControllersFrom } from "@hotwired/stimulus-loading";

import { application } from "cm_admin/controllers/application";
eagerLoadControllersFrom("cm_admin/controllers", application);
