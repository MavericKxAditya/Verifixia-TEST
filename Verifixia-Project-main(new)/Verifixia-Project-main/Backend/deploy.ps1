$Region = "asia-south1"
$ServiceName = "verifixia-backend"
$repoName = "verifixia"

Write-Host "Verifixia Backend Cloud Run Deployment" -ForegroundColor Cyan

$ProjectId = gcloud config get-value project 2>&1 | Where-Object { $_ -notmatch "^WARNING" } | Select-Object -First 1
$ProjectId = $ProjectId.Trim()
if (-not $ProjectId) {
    Write-Host "ERROR: No GCP project set." -ForegroundColor Red
    exit 1
}

Write-Host "Project: $ProjectId" -ForegroundColor Yellow
Write-Host "Region: $Region" -ForegroundColor Yellow
Write-Host "Service: $ServiceName" -ForegroundColor Yellow

Write-Host "Step 1: Enabling required GCP APIs..." -ForegroundColor Cyan
gcloud services enable cloudbuild.googleapis.com run.googleapis.com artifactregistry.googleapis.com --project $ProjectId --quiet 2>&1 | Write-Host

Write-Host "Step 2: Ensuring Artifact Registry repo exists..." -ForegroundColor Cyan
$repoList = gcloud artifacts repositories list --project $ProjectId --location $Region --format "value(name)" 2>&1
$repoExists = $repoList | Select-String -Pattern $repoName -Quiet

if (-not $repoExists) {
    Write-Host "Creating repo $repoName..." -ForegroundColor Yellow
    gcloud artifacts repositories create $repoName --repository-format docker --location $Region --project $ProjectId --description "Verifixia container images" --quiet 2>&1 | Write-Host
    Write-Host "Created repo" -ForegroundColor Green
} else {
    Write-Host "Repo already exists" -ForegroundColor Green
}

$imageTag = "$Region-docker.pkg.dev/$ProjectId/$repoName/${ServiceName}:latest"
Write-Host "Step 3: Building container image via Cloud Build..." -ForegroundColor Cyan
Write-Host "Image: $imageTag" -ForegroundColor DarkGray
Write-Host "This may take 10-15 minutes on first build..." -ForegroundColor DarkGray

gcloud builds submit --tag $imageTag --project $ProjectId --timeout 1800 2>&1 | ForEach-Object { Write-Host $_ }

if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Cloud Build failed." -ForegroundColor Red
    exit 1
}
Write-Host "Image built successfully" -ForegroundColor Green

Write-Host "Step 4: Deploying to Cloud Run..." -ForegroundColor Cyan

gcloud run deploy $ServiceName --image $imageTag --platform managed --region $Region --project $ProjectId --memory 2Gi --cpu 2 --timeout 300 --concurrency 10 --min-instances 0 --max-instances 3 --allow-unauthenticated --set-env-vars "FLASK_ENV=production,FLASK_DEBUG=false,BYPASS_LOGIN=false" --quiet 2>&1 | ForEach-Object { Write-Host $_ }

if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Cloud Run deploy failed." -ForegroundColor Red
    exit 1
}

$serviceUrl = (gcloud run services describe $ServiceName --platform managed --region $Region --project $ProjectId --format "value(status.url)" 2>&1) | Select-Object -First 1
$serviceUrl = $serviceUrl.ToString().Trim()

Write-Host "" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host "  DEPLOYMENT COMPLETE!" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host "Backend URL: $serviceUrl" -ForegroundColor Yellow
Write-Host "Health Check: $serviceUrl/api/health" -ForegroundColor Yellow
Write-Host ""
Write-Host "NEXT STEP: Update Frontend/.env with:" -ForegroundColor Cyan
Write-Host "  VITE_API_BASE_URL=$serviceUrl" -ForegroundColor White
Write-Host "Then rebuild and deploy frontend:" -ForegroundColor Cyan
Write-Host "  cd Frontend; npm run build; firebase deploy" -ForegroundColor White
