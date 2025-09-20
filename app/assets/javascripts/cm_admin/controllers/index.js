// Import and register all your controllers from the importmap via controllers/**/*_controller
import { application } from "cm_admin/controllers/application";
import { eagerLoadControllersFrom } from "@hotwired/stimulus-loading";
import Chartjs from "@stimulus-components/chartjs"
import "chart.js"

application.register("cmchart", Chartjs);
eagerLoadControllersFrom("cm_admin/controllers", application);
