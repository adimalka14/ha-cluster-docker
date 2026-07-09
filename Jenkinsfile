pipeline {
    agent any

    triggers {
        // Run every 5 minutes
        cron('H/5 * * * *')
    }

    environment {
        // Pulled from the webz-004 container's env vars (set in docker-compose.yml from .env)
        FLOATING_IP = "${env.FLOATING_IP}"
        LOG_FILE = "${env.JENKINS_LOG_FILE}"
    }

    stages {
        stage('curl') {
            steps {
                script {
                    // Send curl to floating IP and capture response
                    def response = sh(
                        script: "curl -s --max-time 10 http://${FLOATING_IP}",
                        returnStdout: true
                    ).trim()

                    // Extract server name from HTML response
                    def serverName = sh(
                        script: """echo '${response}' | grep -oP '(?<=Server: )\\w+-\\d+'""",
                        returnStdout: true
                    ).trim()

                    // Get current timestamp
                    def timestamp = sh(
                        script: "date '+%Y-%m-%d %H:%M:%S'",
                        returnStdout: true
                    ).trim()

                    // Append to log file - >> prevents overwriting previous runs
                    sh """
                        echo "${timestamp} | ${serverName} | ${response}" >> ${LOG_FILE}
                    """

                    echo "Logged: ${timestamp} | ${serverName}"
                }
            }
        }
    }

    post {
        failure {
            // Log failure if curl fails
            sh """
                echo "\$(date '+%Y-%m-%d %H:%M:%S') | ERROR | Could not reach floating IP" >> ${LOG_FILE}
            """
        }
    }
}