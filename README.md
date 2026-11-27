# Smart Office Seat & Co-working Space Allocation System

Fresh implementation based on **Project 3** of the DBMS capstone brief.

## Architecture

- MySQL: employees, departments, offices, floors, zones, desks/rooms, amenities, bookings, cancellations and access logs.
- MongoDB: flexible workspace configuration documents and a booking lifecycle mirror for Atlas inspection. MySQL remains authoritative for reservations; each booking action is mirrored to MongoDB.
- Express: REST API connecting both databases.
- React + Vite: dashboard that reads live API data.

## Requirements

- Node.js 20+
- MySQL 8.0+
- MongoDB local installation or MongoDB Atlas connection string

## 1. Create the MySQL database

Open MySQL Workbench and run `database/smart_office_project3.sql`.

This is a **new script**, not the old SQL file. It creates `smart_office_project3` and seeds over 200 records. It begins with `DROP DATABASE IF EXISTS`; if you already have a database with this exact name and need its data, back it up first.

Then run `database/advanced_queries_and_transactions.sql` for reporting queries, transaction demonstrations and RBAC examples.

## 2. Configure and start the backend

```bash
cd backend
npm install
```

Copy `.env.example` to `.env` and fill in your own credentials:

```env
PORT=5000
MYSQL_HOST=localhost
MYSQL_PORT=3306
MYSQL_USER=root
MYSQL_PASSWORD=YOUR_MYSQL_PASSWORD
MYSQL_DATABASE=smart_office_project3
MONGODB_URI=mongodb://127.0.0.1:27017/smart_office_project3
AUTH_SECRET=use-a-long-random-secret-value
```

If `smart_office_project3` already exists from an earlier version, run `database/auth_migration.sql` and `database/booking_approval_migration.sql` in MySQL Workbench. They add the login table and pending approval status without recreating your database. For a fresh setup, the main SQL script includes both features.

### Demo accounts

The seeded employee directory includes manager records. Create the initial account from the sign-in screen using the exact full name and email shown in the Employees list. Example manager emails are `employee003@smartoffice.demo` (facility manager), `employee004@smartoffice.demo` (office admin), and `employee008@smartoffice.demo` (management). Signup verifies the existing staff record and assigns its stored role; people cannot grant themselves manager access. Employee examples include `employee001@smartoffice.demo`.

Start:

```bash
npm run dev
```

The server checks MySQL and MongoDB connections. Test:
- `GET http://localhost:5000/api/health`
- `GET http://localhost:5000/api/dashboard` (sign-in required)
- `GET http://localhost:5000/api/employees` (manager sees directory; employee sees their own record)
- `GET http://localhost:5000/api/workspaces` (sign-in required)
- `GET http://localhost:5000/api/workspace-configs` (MongoDB, sign-in required)

Seed MongoDB workspace configuration documents in another terminal:

```bash
npm run seed:mongo
```

### Show booking activity in MongoDB Atlas

Set `MONGODB_URI` in `backend/.env` to your Atlas driver connection string, including the database name `smart_office_project3`. Ensure your Atlas database user has read/write access and your current IP is allowed in Network Access. Restart the backend. New booking requests, confirmations, cancellations, check-ins and check-outs are written to the `booking_lifecycle` collection. Each document contains the current booking snapshot and an `events` array with the action, status, actor and timestamp.

To copy existing MySQL bookings and their available cancellation/check-in/check-out history into Atlas once, run this from the `backend` folder:

```bash
npm run sync:bookings
```

In Atlas, open **Browse Collections → smart_office_project3 → booking_lifecycle**. The API also reports whether the latest action was mirrored; check the backend terminal if it reports an Atlas sync failure.

## 3. Start the React dashboard

```bash
cd ../frontend
npm install
npm run dev
```

Open the local URL printed by Vite (usually http://localhost:5173).

## API endpoints

| Method | Endpoint | Purpose |
|---|---|---|
| GET | `/api/health` | Database connection status |
| POST | `/api/auth/signup` | Create an account for a registered active employee |
| POST | `/api/auth/login` | Sign in and receive an 8-hour session token |
| GET | `/api/auth/me` | Validate session and load the employee role |
| GET | `/api/dashboard` | Dashboard totals + recent bookings |
| GET | `/api/employees` | Employee list from MySQL |
| GET | `/api/workspaces` | Desks and rooms from MySQL |
| GET | `/api/bookings` | Booking history from MySQL |
| POST | `/api/bookings` | Employees submit pending requests; admins create confirmed bookings |
| POST | `/api/bookings/:id/approve` | Admin approves a pending request; resource conflicts are checked |
| POST | `/api/bookings/:id/cancel` | Cancel a confirmed booking and record its reason |
| POST | `/api/bookings/:id/check-in` | Record check-in |
| POST | `/api/bookings/:id/check-out` | Record check-out |
| GET | `/api/workspace-configs` | Flexible configuration docs from MongoDB |

## Important notes

- MySQL is the source of truth for employee and booking data. The API does not duplicate employees into MongoDB.
- MongoDB Atlas stores flexible workspace configuration documents and a `booking_lifecycle` mirror of booking status and events. MySQL remains the source of truth for bookings; the Atlas collection is for audit/history and project demonstration.
- The API uses parameterized SQL queries. Do not concatenate user input into SQL strings.
- Employees can sign in using their employee ID or email and submit booking requests. Requests stay `PENDING` until a manager, office admin, or management account approves them. Admin-created bookings are confirmed immediately. Employees can cancel their own pending or confirmed reservations; managers can approve or cancel pending requests and create bookings for staff. Roles are read from the employee record and enforced by the API. Store a private random `AUTH_SECRET` in `backend/.env` for stable sessions; without it, the server creates a temporary secret at startup and existing sessions expire when restarted.
- This is an educational capstone application. Use HTTPS, rate limits, backups, and managed secrets before deployment beyond a classroom demo.
- SQL roles may require an account with permission to create roles and grant privileges. Run that section separately if your local MySQL account does not have those privileges.
