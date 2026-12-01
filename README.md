# FRYCOUNT: Milkfish Fry Counting and Density Estimation Using Image Processing

## Project Overview

FryCount is a web-based system designed to assist in counting milkfish fry and estimating their sample density using image processing and deep learning.

The system uses a YOLO11n object detection model to identify and count milkfish fry from uploaded images. It aims to help users perform fry counting more efficiently and reduce the need for manual counting.

Users can upload a milkfish fry image, provide the corresponding sample water volume, and view the system-generated counting and density estimation results.

## Objectives

The project aims to:

1. Develop a web-based platform that allows users to upload milkfish fry images.
2. Implement an image-processing and computer-vision model for detecting and counting milkfish fry.
3. Calculate sample density in fry per liter using the detected fry count and recorded water volume.
4. Provide a record-keeping dashboard for storing and viewing analysis history.
5. Evaluate the system's counting accuracy, functional suitability, usability, and user satisfaction.

## Technologies Used

| Component | Technology |
|---|---|
| Frontend | Flutter Web / Dart |
| Backend | Python FastAPI |
| Object Detection | YOLO11n |
| Database | PostgreSQL |
| Model Framework | Ultralytics YOLO |
| Development Tools | Visual Studio Code, Git, GitHub |

## System Architecture

FryCount follows a three-tier architecture:

- **Presentation Layer:** Flutter Web provides the user interface for image uploading, sample water-volume input, result viewing, and analysis history.
- **Application Layer:** Python FastAPI handles requests, validates uploaded images, runs YOLO11n inference, counts detected fry, and calculates sample density.
- **Data Layer:** PostgreSQL stores user accounts and analysis records.

## Main System Features

- Milkfish fry image upload
- Image preview
- YOLO11n-based fry detection
- Automatic fry counting
- Sample density calculation in fry per liter
- Annotated image and analysis results
- Analysis history and dashboard

## Density Calculation

The system estimates sample density using:

**Density = Detected Fry Count / Sample Water Volume**

The result is expressed in fry per liter (fry/L).

The calculated density represents the submitted sample and should not automatically be interpreted as the density of the entire pond.

## Dataset Information

The project uses a Roboflow Version 1 dataset export containing 2,626 images:

- Training images: 2,424
- Validation images: 101
- Testing images: 101

The project documentation separately records 150 original source photographs. The exported dataset includes processed images, so these figures represent different dataset counts.

## Project Structure

The repository contains the Flutter Web frontend, FastAPI backend, supporting assets, and model-related files.

- `lib/` – Flutter application source code
- `web/` – Flutter Web configuration and web assets
- `assets/` – Images and other application assets
- `backend/` – FastAPI backend source code
- `android/` – Android platform configuration
- `pubspec.yaml` – Flutter dependencies and project configuration

## Project Status

FryCount is currently at the preliminary implementation and testing stage. The system demonstrates its main image-upload, fry-detection, counting, and density-estimation workflow. Further testing and validation are needed to establish its overall reliability, detection accuracy, usability, and completeness.

## Developers

- Roden F. Lusica
- Renz N. Estopito
- Ian S. Basalo

