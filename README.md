# HackX: Decentralized Hackathon Platform

## Overview

HackX is a decentralized platform for organizing hackathons on-chain. It enables automated registration, team creation, project submissions, transparent judging, sponsor contributions, and prize distribution.

## Features

* Hackathon event creation with configurable timelines, tracks, and prize pools
* Participant registration with skills and on-chain identity
* Team creation and collaboration
* Project submissions with repositories and demo links
* Judge management with weighted scoring and feedback
* Multiple judging mechanisms: panel, community, or hybrid
* Sponsor contributions with custom prize allocations
* Prize pool funding in STX or SIP-010 tokens
* Event activity logging for full transparency

## Data Structures

* **hackathons**: Event details and metadata
* **participants**: Registered participants and their status
* **teams**: Team information and membership
* **projects**: Submitted projects with status and scores
* **judges**: Judges with expertise, tracks, and assignments
* **scores**: Judge scores and feedback for projects
* **prizes**: Prize definitions and winners
* **sponsors**: Sponsors and their contributions
* **event-activity**: On-chain event logs

## Key Functions

* `create-hackathon`: Create a new hackathon event
* `register-as-participant`: Register for a hackathon
* `create-team`: Create a team for a hackathon
* `join-team`: Join an existing team
* `submit-project`: Submit a project for evaluation
* `add-judge`: Add a judge to the hackathon
* `accept-judge-invitation`: Accept a judge role
* `submit-scores`: Submit scores and feedback for projects
* `fund-prize-pool-stx`: Fund prize pool with STX
* `fund-prize-pool-ft`: Fund prize pool with SIP-010 tokens
* `update-hackathon-status`: Update event lifecycle status

## Error Codes

* `u400`: Invalid input
* `u401`: Unauthorized action
* `u404`: Not found
* `u409`: Already exists
* `u410`: Deadline passed
* `u411`: Invalid status
* `u412`: Insufficient funds
* `u413`: Maximum limit reached

## Token Support

* **STX** for native funding
* **SIP-010 fungible tokens** for custom funding models

## Governance

* Platform fee percentage with configurable recipient
* Minimum percentage of prize pool allocated to participants
