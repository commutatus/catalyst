# Adding Alert Feature ⚠️

## Overview

The Alert feature has been added to CmAdmin to provide a standardized method for displaying alerts and notifications to users. This documentation outlines how to use the Alert, including its configuration, types, and examples.

## Features

- **Customizable Alerts:** Display alerts with headers, bodies, and specific types.
- **Conditional Display:** Control when alerts should be shown based on dynamic conditions.
- **Type Support:** Supports four predefined types of alerts: `info`, `success`, `danger`, and `warning`.

## Usage

The Alert Banner is implemented using the `alert_box` helper. Below are the key elements and their usage:

### Syntax

**1. Using Parameters:**

```ruby
alert_box header:"Title", body:["Body1", "Body2"], type: :info, display_if:->(arg){arg.present?}, html_attrs:{}
```

**2. Using a Partial:**

```ruby
alert_box partial:"/users/sessions/alert", display_if:->(arg){arg.present?}, html_attrs:{}
```

### Parameters

- **`header:`** (optional) - The title text for the alert.
- **`body:`** (optional) - An array of strings to display as the body of the alert.
- **`type:`** (optional) - The type of alert. Accepts one of the following symbols: `:info`, `:success`, `:danger`, `:warning`.
- **`partial:`** (optional) - The path to a custom partial or HTML for the alert.
- **`display_if:`** (optional) - A lambda function that determines whether the alert should be shown. Should return a boolean.
- **`html_attrs:`** (optional) - Additional HTML attributes to apply to the alert. Note: This has no effect on partials.

## Types of Alerts

The following types are supported:

- **`info`** - Blue alert for informational messages.
- **`success`** - Green alert for successful actions or positive feedback.
- **`danger`** - Red alert for errors or critical warnings.
- **`warning`** - Yellow alert for cautionary messages.

### Examples

#### Example 1: Basic Info Alert

```ruby
alert_box header:"Information", body:["This is an informational message."], type: :info, display_if:->(arg){arg.present?}
```

- **Screenshot:** ![image](https://github.com/user-attachments/assets/4ff85594-c9e4-46bb-98e4-fa70a2a61827)
- **Screenshot:** ![image](https://github.com/user-attachments/assets/7b749683-f771-4187-8a67-4a165f8fd1d0)
- **Description:** Displays an alert with a title and body text.

#### Example 2: Using Partial

```ruby
alert_box partial:"/check/alert", display_if:->(arg){arg.present?}
```
- **Screenshot:** ![image](https://github.com/user-attachments/assets/6ea6dc94-3c60-48f8-a52c-a945f071fadd)
- **Screenshot:** ![image](https://github.com/user-attachments/assets/83108d33-a083-49e8-ad62-0d868ed5d1af)
- **Description:** Displays a custom partial for the alert, allowing for more customized HTML or content.

### Important Notes

- **Nested Sections:** Alerts cannot be placed inside nested sections. If added within a nested section, the alert will appear on the wrapped `cm_show_section`.
- **Unsupported Types:** Only the specified types (`info`, `success`, `danger`, `warning`) are supported. Any other type will default to a standard div.

## Screenshots and Recordings

- **Example Screenshots:** Included to demonstrate the appearance and behavior of different types of alerts.
- **Recordings:** [Screencast from 08-29-2024 06:17:49 PM.webm](https://github.com/user-attachments/assets/2cc41992-a24b-4eef-a38c-d4bc54776a62)
