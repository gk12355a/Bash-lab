for i in {1..1000}; do
    echo "$(date) - INFO - Application is running - $i" \
    | sudo tee -a /var/log/myapp/app.log > /dev/null
done