BOOKING_TOOL = {
    "type": "function",
    "function": {
        "name": "create_booking",
        "description": (
            "Create a job booking after collecting customer name, "
            "postcode, address, and problem description. Call this "
            "ONLY after all details are collected."
        ),
        "parameters": {
            "type": "object",
            "properties": {
                "customer_name": {
                    "type": "string",
                    "description": "Customer full name"
                },
                "postcode": {
                    "type": "string",
                    "description": "UK postcode with space"
                },
                "address": {
                    "type": "string",
                    "description": "Full street address"
                },
                "problem_description": {
                    "type": "string",
                    "description": "One-line summary of the issue"
                },
            },
            "required": [
                "customer_name",
                "postcode",
                "address",
                "problem_description"
            ],
        },
    },
}
