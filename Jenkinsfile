pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
        buildDiscarder(logRotator(numToKeepStr: '10'))
    }

    environment {
        AWS_REGION        = 'ap-south-1'
        AWS_ACCOUNT_ID    = '043984013124'
        ECR_REPOSITORY    = 'eks-project-nginx'
        EKS_CLUSTER       = 'jenkins-eks-lab'
        K8S_NAMESPACE     = 'dev'
        DEPLOYMENT_NAME   = 'nginx-app'
        CONTAINER_NAME    = 'nginx'
        SONARQUBE_SERVER = 'SonarQube'
    }

    stages {

        stage('Checkout') {
            steps {
                checkout scm

                sh '''
                    echo "Source code checkout completed"
                    git log -1 --oneline
                    ls -la
                '''
            }
        }

        stage('Validate Source and Manifests') {
            steps {
                sh '''
                    set -e

                    test -f Dockerfile
                    test -f index.html
                    test -f Jenkinsfile
                    test -f manifests/nginx-deployment.yaml
                    test -f manifests/nginx-service.yaml

                    echo "Required files are present"
                '''
            }
        }

        stage('SonarQube Code Analysis') {
            steps {
                withSonarQubeEnv("${SONARQUBE_SERVER}") {
                    sh '''
                        set -e

                        docker run --rm \
                          -e SONAR_HOST_URL="$SONAR_HOST_URL" \
                          -e SONAR_TOKEN="$SONAR_AUTH_TOKEN" \
                          -v "$WORKSPACE:/usr/src" \
                          sonarsource/sonar-scanner-cli:latest \
                          -Dsonar.projectKey=eks-project-nginx \
                          -Dsonar.projectName=eks-project-nginx \
                          -Dsonar.sources=. \
                          -Dsonar.exclusions=manifests/**,Jenkinsfile
                    '''
                }
            }
        }

        stage('AWS and EKS Preflight') {
            steps {
                sh '''
                    set -e

                    echo "Checking AWS identity"
                    aws sts get-caller-identity

                    echo "Updating EKS kubeconfig"
                    aws eks update-kubeconfig \
                      --region "$AWS_REGION" \
                      --name "$EKS_CLUSTER"

                    echo "Checking Kubernetes nodes"
                    kubectl get nodes

                    echo "Checking application namespace"
                    kubectl get namespace "$K8S_NAMESPACE"
                '''
            }
        }

        stage('Build Docker Image') {
            steps {
                script {
                    env.IMAGE_TAG = sh(
                        script: 'git rev-parse --short=7 HEAD',
                        returnStdout: true
                    ).trim() + "-${BUILD_NUMBER}"

                    env.ECR_URI = "${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/${ECR_REPOSITORY}"

                    env.IMAGE_URI = "${ECR_URI}:${IMAGE_TAG}"
                }

                sh '''
                    set -e

                    echo "Building Docker image:"
                    echo "$IMAGE_URI"

                    docker build \
                      --pull \
                      -t "$IMAGE_URI" \
                      .

                    docker images "$IMAGE_URI"
                '''
            }
        }

        stage('Trivy Filesystem Scan') {
            steps {
                sh '''
                    set -e

                    echo "Scanning source files for vulnerabilities, secrets and misconfigurations"

                    docker run --rm \
                      -v "$WORKSPACE:/workspace" \
                      aquasec/trivy:latest \
                      fs \
                      --scanners vuln,secret,misconfig \
                      --severity HIGH,CRITICAL \
                      --ignore-unfixed \
                      --exit-code 1 \
                      /workspace
                '''
            }
        }

        stage('Trivy Image Scan') {
            steps {
                sh '''
                    set -e

                    echo "Scanning Docker image:"
                    echo "$IMAGE_URI"

                    docker run --rm \
                      -v /var/run/docker.sock:/var/run/docker.sock \
                      aquasec/trivy:latest \
                      image \
                      --severity HIGH,CRITICAL \
                      --ignore-unfixed \
                      --exit-code 1 \
                      "$IMAGE_URI"
                '''
            }
        }

        stage('Authenticate to ECR') {
            steps {
                sh '''
                    set -e

                    echo "Authenticating with Amazon ECR"

                    aws ecr get-login-password \
                      --region "$AWS_REGION" \
                    | docker login \
                      --username AWS \
                      --password-stdin \
                      "$AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com"
                '''
            }
        }

        stage('Push Image to ECR') {
            steps {
                sh '''
                    set -e

                    echo "Pushing Docker image to ECR"

                    docker push "$IMAGE_URI"

                    echo "Successfully pushed image:"
                    echo "$IMAGE_URI"
                '''
            }
        }

        stage('Deploy to EKS') {
            steps {
                sh '''
                    set -e

                    echo "Deploying image to EKS"
                    echo "$IMAGE_URI"

                    kubectl set image \
                      deployment/"$DEPLOYMENT_NAME" \
                      "$CONTAINER_NAME"="$IMAGE_URI" \
                      -n "$K8S_NAMESPACE"

                    echo "Waiting for deployment rollout"

                    kubectl rollout status \
                      deployment/"$DEPLOYMENT_NAME" \
                      -n "$K8S_NAMESPACE" \
                      --timeout=180s
                '''
            }
        }

        stage('Application Health Verification') {
            steps {
                sh '''
                    set -e

                    echo "Checking deployment status"

                    kubectl get deployment "$DEPLOYMENT_NAME" \
                      -n "$K8S_NAMESPACE"

                    echo "Checking application pods"

                    kubectl get pods \
                      -n "$K8S_NAMESPACE" \
                      -o wide

                    echo "Checking Kubernetes services"

                    kubectl get services \
                      -n "$K8S_NAMESPACE"

                    echo "Checking ready replicas"

                    kubectl get deployment "$DEPLOYMENT_NAME" \
                      -n "$K8S_NAMESPACE" \
                      -o jsonpath='{.status.readyReplicas}{" / "}{.spec.replicas}{" Ready"}{"\\n"}'
                '''
            }
        }
    }

    post {
        success {
            echo 'CI/CD pipeline completed successfully.'
        }

        failure {
            echo 'Pipeline failed. Review the failed stage and Jenkins console output.'
        }

        always {
            echo 'Pipeline execution completed.'
        }
    }
}
