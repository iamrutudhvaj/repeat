# Repeat - Task Management Application

Repeat is a feature-rich task management application built with Flutter that helps users organize and track recurring tasks with an intuitive interface.

![Repeat Logo](assets/logo.png)

## Features

- **Task Management**: Create, edit, and delete tasks with various recurrence patterns
- **Recurring Tasks**: Support for one-time, daily, weekly, and monthly recurring tasks
- **Task Prioritization**: Assign priority levels to tasks
- **Task Completion Tracking**: Mark tasks as completed and track completion history
- **Comprehensive Reports**: Generate visual reports and analytics of task completion
- **PDF Export**: Export reports as PDF documents for sharing or archiving
- **Flexible Filtering**: Filter tasks by date, type, and completion status
- **Clean UI**: Intuitive user interface with Material Design 3

## Screens

### Home Page
- Calendar view for selecting dates
- List of tasks for the selected date
- Task filtering capabilities
- Navigation drawer for app features

### Add Task Page
- Form to create new tasks
- Options for task type (once, daily, weekly, monthly)
- Date selection for due dates
- Priority selection
- Description field for task details

### Edit Task Page
- Edit existing task details
- Update recurrence pattern
- Change priority

### Report Page
- Date range selection for reports
- Task completion statistics
- Visual charts for completion rates
- PDF export functionality
- Share reports with other applications

### Splash Page
- Application loading screen with logo

## Technical Implementation

### Architecture
The application follows a simple but effective structure:
- **Models**: Define data structures for tasks and instances
- **Screens**: UI implementation for different features
- **Services**: Database operations and business logic

### Database
- SQLite database using `sqflite` package
- Tables for tasks and task instances
- Automatic generation of recurring task instances

### Dependencies
- `sqflite`: Local SQL database
- `intl`: For date formatting and localization
- `fl_chart`: For chart visualization in reports
- `pdf`: For generating PDF reports
- `path_provider`: For file system access
- `open_file`: For opening generated PDF files
- `share_plus`: For sharing reports with other apps

## Getting Started

### Prerequisites
- Flutter SDK (3.8.1 or later)
- Dart SDK (3.8.1 or later)

### Installation

1. Clone the repository
```
git clone https://github.com/iamrutudhvaj/repeat.git
```

2. Navigate to project directory
```
cd repeat
```

3. Install dependencies
```
flutter pub get
```

4. Run the app
```
flutter run
```

## Future Improvements

- Task categories/tags
- Cloud synchronization
- Reminder notifications
- Dark mode support
- More visualization options in reports
- Enhanced filtering capabilities

## License

This project is licensed under the MIT License - see the LICENSE file for details.
